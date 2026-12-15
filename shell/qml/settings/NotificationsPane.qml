pragma ComponentBehavior: Bound
import QtQuick
import "../bar"
import "../controlcentre"
import ".."
import "../lib/notifications.js" as N
import "../lib/prefs.js" as P

// System Settings > Notifications: Do Not Disturb (Focus) and its schedule,
// whether banners show and for how long, and a switch per app that has sent
// one. All of it is Preferences keys (notifications.*, focus.*) that the
// notification server and the Focus service read.
Column {
    id: root

    property var prefs: null
    property var focusState: null
    property var notifications: null

    spacing: Tokens.setSectionGap

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }
    function locked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }

    readonly property var timeModel: {
        var out = [];
        for (var m = 0; m < 24 * 60; m += 30) {
            var t = String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
            out.push({ value: t, label: t });
        }
        return out;
    }
    function withValue(model, v) {
        return model.some(m => m.value === v) ? model : [{ value: v, label: v }].concat(model);
    }

    // Seconds a banner stays; the chosen one is listed even when it isn't a
    // preset (Nix can set any).
    readonly property var secondsModel: [2, 3, 5, 8, 10, 15, 30].map(n => ({ value: String(n), label: n + " seconds" }))
    function secondsChoices() {
        var v = String(root.value("notifications.bannerSeconds"));
        if (root.secondsModel.some(m => m.value === v))
            return root.secondsModel;
        return root.secondsModel.concat([{ value: v, label: v + " seconds" }]).sort((a, b) => Number(a.value) - Number(b.value));
    }

    readonly property var apps: N.appsOf(root.notifications ? root.notifications.history : [], root.value("notifications.muted"))

    function setMuted(key, muted) {
        var list = root.value("notifications.muted").filter(k => k !== key);
        if (muted)
            list.push(key);
        root.prefs.set("notifications.muted", list);
    }

    SettingsGroup {
        title: "Do Not Disturb"
        SettingsRow {
            first: true
            title: "Do Not Disturb"
            subtitle: "Silences banners; they still reach Notification Centre. Critical ones come through."
            MacSwitch {
                checked: root.focusState ? root.focusState.on : false
                onToggled: if (root.focusState)
                    root.focusState.toggle()
            }
        }
        SettingsRow {
            visible: root.prefs !== null
            locked: root.locked("focus.schedule")
            title: "Schedule"
            MacSwitch {
                checked: root.value("focus.schedule")
                onToggled: root.prefs.set("focus.schedule", !root.value("focus.schedule"))
            }
        }
        SettingsRow {
            visible: root.prefs !== null && root.value("focus.schedule")
            locked: root.locked("focus.from") || root.locked("focus.to")
            title: "From"
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("focus.from"))
                value: root.value("focus.from")
                onPicked: v => root.prefs.set("focus.from", v)
            }
            Text {
                text: "To"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setCaptionSize
                anchors.verticalCenter: parent.verticalCenter
            }
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.withValue(root.timeModel, root.value("focus.to"))
                value: root.value("focus.to")
                onPicked: v => root.prefs.set("focus.to", v)
            }
        }
    }

    SettingsGroup {
        visible: root.prefs !== null
        title: "Banners"
        SettingsRow {
            first: true
            locked: root.locked("notifications.banners")
            title: "Show banners"
            subtitle: "Off keeps new notifications in Notification Centre only."
            MacSwitch {
                checked: root.value("notifications.banners")
                onToggled: root.prefs.set("notifications.banners", !root.value("notifications.banners"))
            }
        }
        SettingsRow {
            locked: root.locked("notifications.bannerSeconds")
            title: "Banner time"
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                model: root.secondsChoices()
                value: String(root.value("notifications.bannerSeconds"))
                onPicked: v => root.prefs.set("notifications.bannerSeconds", Number(v))
            }
        }
    }

    SettingsGroup {
        visible: root.prefs !== null
        title: "Applications"
        Repeater {
            model: root.apps
            delegate: SettingsRow {
                id: appRow
                required property var modelData
                required property int index
                first: appRow.index === 0
                locked: root.locked("notifications.muted")
                title: appRow.modelData.name
                MacSwitch {
                    checked: !appRow.modelData.muted
                    onToggled: root.setMuted(appRow.modelData.key, !appRow.modelData.muted)
                }
            }
        }
    }

    Text {
        visible: root.prefs !== null
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.apps.length === 0
            ? "Apps are listed here once they have sent a notification."
            : "Switch an app off to stop its banners. Its notifications still reach Notification Centre."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
