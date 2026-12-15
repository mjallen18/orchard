import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import ".."
import "../lib/notifications.js" as N

// The notification server, history and banner queue. The one owner of
// org.freedesktop.Notifications; banners and the Notification Centre
// only read `banners`/`history` and call the functions below.
Item {
    id: root

    property var launcher: null
    property var windows: null
    property var focusSource: null
    // Preferences: banners on or off, how long they stay, muted apps.
    property var prefs: null

    // Entries, newest first. Shape: see lib/notifications.js.
    property var history: []
    property var banners: []
    // Set by the Notification Centre panel; suppresses new banners.
    property bool centreOpen: false
    // Any Control Centre is open; suppresses new banners like centreOpen.
    property bool controlCentreOpen: false

    // id -> live Notification object, and id -> banner timeout in ms.
    property var _live: ({})
    property var _timeouts: ({})
    property var _refreshing: ({})
    property int _serial: 0

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/orchard"
    property string _pending: ""
    // A write is pending; a load must not overwrite the value being saved.
    property bool _dirty: false
    // When the oldest unsaved change was made (0 = none pending).
    property double _firstPendingAt: 0

    visible: false

    // ---- public interface ----

    function activate(id) {
        var n = root._live[id];
        var e = root._find(id);
        var done = false;
        if (n) {
            for (var i = 0; i < n.actions.length; i++) {
                if (n.actions[i].identifier === "default") {
                    n.actions[i].invoke();
                    done = true;
                    break;
                }
            }
        }
        if (!done && e && e.key !== "" && root.launcher)
            root.launcher.activate(e.key);
        root.dismiss(id);
    }

    function dismiss(id) {
        root.banners = N.removeId(root.banners, id);
        var had = root._find(id) !== null;
        root.history = N.removeId(root.history, id);
        if (had)
            root._save();
        var n = root._live[id];
        if (n)
            n.dismiss();
    }

    function hideBanner(id) {
        root.banners = N.removeId(root.banners, id);
        // A transient notification is not kept; once its banner is gone the
        // server-side object would otherwise stay tracked forever.
        var n = root._live[id];
        if (n && n.transient)
            n.expire();
    }

    function invokeAction(id, identifier) {
        var n = root._live[id];
        if (n) {
            for (var i = 0; i < n.actions.length; i++) {
                if (n.actions[i].identifier === identifier) {
                    n.actions[i].invoke();
                    break;
                }
            }
        }
        root.dismiss(id);
    }

    function sendReply(id, text) {
        var n = root._live[id];
        if (n && n.hasInlineReply)
            n.sendInlineReply(text);
        root.dismiss(id);
    }

    function clearGroup(gkey) {
        root.history.filter(e => N.groupKey(e) === gkey).forEach(e => root.dismiss(e.id));
        root.banners.filter(e => N.groupKey(e) === gkey).forEach(e => root.dismiss(e.id));
    }

    function clearAll() {
        root.history.slice().forEach(e => root.dismiss(e.id));
        root.banners.slice().forEach(e => root.dismiss(e.id));
    }

    function liveActions(id) {
        var n = root._live[id];
        if (!n)
            return [];
        var out = [];
        for (var i = 0; i < n.actions.length; i++)
            out.push({ identifier: n.actions[i].identifier, text: n.actions[i].text });
        return out;
    }

    function replyPlaceholder(id) {
        var n = root._live[id];
        return (n && n.hasInlineReply) ? String(n.inlineReplyPlaceholder) : "";
    }

    readonly property int _defaultMs: root.prefs ? root.prefs.values["notifications.bannerSeconds"] * 1000 : Tokens.notifTimeoutMs

    // Banner timeout in ms for a banner id; 0 means sticky.
    function bannerTimeout(id) {
        var t = root._timeouts[id];
        return t === undefined ? root._defaultMs : t;
    }

    // ---- internals ----

    function _find(id) {
        for (var i = 0; i < root.history.length; i++)
            if (root.history[i].id === id)
                return root.history[i];
        return null;
    }

    function _appEntries() {
        // qmllint disable missing-property
        var list = DesktopEntries.applications.values;
        // qmllint enable missing-property
        var out = [];
        for (var i = 0; i < list.length; i++)
            out.push({ key: String(list[i].id).replace(/\.desktop$/, ""), name: list[i].name });
        return out;
    }

    function _urgency(u) {
        if (u === NotificationUrgency.Critical)
            return "critical";
        if (u === NotificationUrgency.Low)
            return "low";
        return "normal";
    }

    function _setLive(id, live) {
        var e = root._find(id);
        if (!e || e.live === live)
            return;
        var c = Object.assign({}, e);
        c.live = live;
        root.history = N.upsert(root.history, c);
    }

    // Same-content key, to pair a notification re-emitted after a hot reload
    // with its restored history entry.
    function _sig(e) {
        return e.appName + "\u0000" + e.summary + "\u0000" + e.body;
    }

    function _trimHistory() {
        // Upserts replace in place, so sort newest first before trimming.
        var sorted = root.history.slice().sort((a, b) => b.time - a.time);
        var kept = N.trim(sorted, Date.now(), Tokens.notifHistoryMax, Tokens.notifHistoryMaxAgeMs);
        var keep = {};
        kept.forEach(e => {
            keep[e.id] = true;
        });
        root.history = kept;
        // Dropped entries must not leave their server object tracked.
        // expire() closes with Expired, which never removes history entries.
        sorted.forEach(e => {
            var n = root._live[e.id];
            if (!keep[e.id] && n)
                n.expire();
        });
    }

    // The banner timeout for n. expireTimeout is raw D-Bus milliseconds
    // (notification.cpp:115), whatever the Quickshell docs say.
    function _setTimeout(n) {
        var t = Object.assign({}, root._timeouts);
        t[n.id] = N.bannerTimeoutMs(root._urgency(n.urgency), n.expireTimeout, root._defaultMs);
        root._timeouts = t;
    }

    function _connect(n) {
        var id = n.id;
        var m = Object.assign({}, root._live);
        m[id] = n;
        root._live = m;
        // A replace (notify-send -r) updates this object in place and fires
        // several change signals; coalesce them into one refresh.
        var changed = () => root._queueRefresh(id);
        [n.summaryChanged, n.bodyChanged, n.appNameChanged, n.appIconChanged, n.imageChanged,
         n.urgencyChanged, n.actionsChanged, n.expireTimeoutChanged, n.transientChanged,
         n.desktopEntryChanged].forEach(sig => sig.connect(changed));
        n.closed.connect(reason => {
            var m2 = Object.assign({}, root._live);
            delete m2[id];
            root._live = m2;
            var t = Object.assign({}, root._timeouts);
            delete t[id];
            root._timeouts = t;
            if (reason === NotificationCloseReason.CloseRequested) {
                root.banners = N.removeId(root.banners, id);
                if (root._find(id) !== null) {
                    root.history = N.removeId(root.history, id);
                    root._save();
                }
            } else {
                root._setLive(id, false);
                root._save();
            }
        });
    }

    function _queueRefresh(id) {
        if (root._refreshing[id])
            return;
        root._refreshing[id] = true;
        Qt.callLater(() => {
            delete root._refreshing[id];
            var n = root._live[id];
            if (n)
                root._refresh(n);
        });
    }

    function _entryFor(n) {
        var wk = root.windows ? root.windows.windows.map(w => w.appKey) : [];
        return {
            id: n.id,
            key: N.appKeyFor({ desktopEntry: n.desktopEntry, appName: n.appName }, root._appEntries(), wk),
            appName: String(n.appName),
            appIcon: String(n.appIcon),
            summary: String(n.summary),
            body: String(n.body),
            image: String(n.image),
            urgency: root._urgency(n.urgency),
            time: Date.now(),
            live: true
        };
    }

    // (Re)build the entry for a live notification: new and replaced alike.
    function _refresh(n) {
        // time is bumped on every refresh: an updated notification reads
        // "now" and moves to the top, as on macOS.
        var e = root._entryFor(n);
        root._setTimeout(n);
        if (n.transient) {
            if (root._find(e.id) !== null) {
                root.history = N.removeId(root.history, e.id);
                root._save();
            }
        } else {
            root.history = N.upsert(root.history, e);
            root._trimHistory();
            root._save();
        }
        // A fresh object with a new serial, so a banner binding sees the
        // change and restarts its timer.
        root._serial++;
        var b = Object.assign({}, e);
        b.serial = root._serial;
        var bannersOn = root.prefs ? root.prefs.values["notifications.banners"] : true;
        var muted = root.prefs ? root.prefs.values["notifications.muted"] : [];
        if (N.bannerAllowed(e, bannersOn, muted)
                && N.showsBanner(e.urgency, root.focusSource ? root.focusSource.on : false, root.centreOpen || root.controlCentreOpen)) {
            root.banners = N.upsert(root.banners, b);
        } else {
            root.banners = N.removeId(root.banners, e.id);
            // Suppressed and not kept: nothing else will ever close it.
            if (n.transient)
                n.expire();
        }
    }

    // After a hot reload (keepOnReload) the server re-emits every notification
    // it still tracks. They are not new: no banner, and their time is kept.
    function _adopt(n) {
        root._setTimeout(n);
        if (root._find(n.id) !== null) {
            root._setLive(n.id, true);
            return;
        }
        if (n.transient)
            return;
        // History comes from the file with negative ids, so pair by content
        // and replace the restored copy, keeping its original time.
        var e = root._entryFor(n);
        var sig = root._sig(e);
        var old = root.history.find(h => h.id < 0 && root._sig(h) === sig);
        if (old) {
            e.time = old.time;
            root.history = N.removeId(root.history, old.id);
        }
        root.history = N.upsert(root.history, e);
        root._trimHistory();
        root._save();
    }

    function _onNotification(n) {
        n.tracked = true;
        root._connect(n);
        if (n.lastGeneration)
            root._adopt(n);
        else
            root._refresh(n);
    }

    function _save() {
        root._dirty = true;
        var now = Date.now();
        if (root._firstPendingAt === 0)
            root._firstPendingAt = now;
        // Debounce, but never hold a change longer than 4x the delay even if
        // notifications keep arriving.
        var left = Tokens.notifSaveDelayMs * 4 - (now - root._firstPendingAt);
        saveTimer.interval = Math.max(1, Math.min(Tokens.notifSaveDelayMs, left));
        saveTimer.restart();
    }

    function _flush() {
        root._firstPendingAt = 0;
        root._pending = N.serializeHistory(root.history);
        // Writes are queued behind mkdir so the first one finds the directory.
        if (!mkdir.running)
            mkdir.running = true;
    }

    Component.onDestruction: {
        // Flush a pending save (the directory exists from earlier saves).
        if (saveTimer.running) {
            saveTimer.stop();
            file.blockWrites = true;
            file.setText(N.serializeHistory(root.history));
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        persistenceSupported: true
        onNotification: n => root._onNotification(n)
    }

    Timer {
        id: saveTimer
        interval: Tokens.notifSaveDelayMs
        onTriggered: root._flush()
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: file.setText(root._pending)
    }

    FileView {
        id: file
        path: root.dir + "/notifications.json"
        printErrors: false // a missing file on first run is normal
        atomicWrites: true
        // Tiny file: block so a save can never cancel the initial read.
        blockLoading: true
        onSaved: root._dirty = false
        onLoaded: {
            var now = Date.now();
            var loaded = N.parseHistory(file.text(), now);
            // A notification re-emitted after a hot reload may already be in
            // history; it keeps its place and takes the stored time.
            var cur = root.history.slice();
            var rest = [];
            loaded.forEach(e => {
                var sig = root._sig(e);
                var at = cur.findIndex(c => c.id > 0 && c.live && root._sig(c) === sig);
                if (at >= 0) {
                    var c = Object.assign({}, cur[at]);
                    c.time = e.time;
                    cur[at] = c;
                } else {
                    rest.push(e);
                }
            });
            var merged = cur.concat(rest);
            merged.sort((a, b) => b.time - a.time);
            root.history = N.trim(merged, now, Tokens.notifHistoryMax, Tokens.notifHistoryMaxAgeMs);
            // The file was a stale read if anything arrived meanwhile.
            if (root._dirty)
                root._save();
        }
        // loadFailed: start empty.
    }
}
