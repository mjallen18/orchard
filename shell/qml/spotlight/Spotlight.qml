pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../controlcentre"
import "../services"
import "../lib/spotlight.js" as S
import "../lib/clipboard.js" as C
import "../lib/settings.js" as St

// Spotlight (⌘Space): a full-screen transparent layer on the focused monitor
// holding one glass card. The layer rule blurs only non-transparent pixels, so
// just the card is blurred while the empty area still catches the click that
// closes the panel.
PanelWindow {
    id: root

    property var windows: null
    property var launcher: null
    property var clipboard: null
    property bool open: false

    // Ranked apps for the current text; recomputed on every keystroke.
    property var apps: []
    // Plain app objects the ranked keys are joined back to.
    property var allEntries: []
    property bool touched: false
    property string selectedId: ""

    readonly property var q: S.classify(field.text)
    readonly property var sections: S.sections(root.q, root.appItems(), calculator.result || null, fileSearch.files, root.clipItems, root.panes)
    // System Settings panes matching the text (lib/settings.js keywords).
    readonly property var panes: S.rankPanes([].concat.apply([], St.SIDEBAR), field.text, Tokens.spotlightMaxPanes)
    // Clipboard history items while the query is "clip ..." (else null).
    readonly property var clipItems: {
        var f = C.trigger(field.text);
        if (f === null)
            return null;
        if (root.clipboard && !root.clipboard.enabled)
            return C.offItems();
        return C.items(C.filter(root.clipboard ? root.clipboard.entries : [], f));
    }
    readonly property var flat: S.flatten(root.sections)

    function toggle() {
        if (root.open) {
            root.open = false;
            return;
        }
        // Map on the monitor the user is working on.
        var name = "";
        // qmllint disable missing-property
        if (Hyprland.focusedMonitor)
            name = Hyprland.focusedMonitor.name;
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        var pick = screens.length > 0 ? screens[0] : null;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name) {
                pick = screens[i];
                break;
            }
        }
        if (pick)
            root.screen = pick;
        field.text = "";
        root.touched = false;
        root.open = true;
        Qt.callLater(() => field.forceActiveFocus());
    }

    // Opens with the history showing (Cmd+Shift+V).
    function openClipboard() {
        if (!root.open)
            root.toggle();
        field.text = "clip ";
        field.cursorPosition = field.text.length;
    }

    // Desktop entries as plain objects for lib/spotlight.js rankApps.
    function allApps() {
        // qmllint disable missing-property
        var list = DesktopEntries.applications.values;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var e = list[i];
            out.push({
                key: String(e.id).replace(/\.desktop$/, ""),
                name: e.name,
                genericName: e.genericName,
                keywords: Array.from(e.keywords || []),
                exec: e.execString,
                noDisplay: e.noDisplay
            });
        }
        // qmllint enable missing-property
        return out;
    }

    function refreshApps() {
        root.allEntries = root.allApps();
        root.apps = S.rankApps(root.allEntries, field.text, root.launcher ? root.launcher.recents : ({}), Date.now(), Tokens.spotlightMaxApps);
    }

    // Apps with the icons the Dock shows.
    function appItems() {
        return S.appRows(root.apps, root.allEntries).map(a => ({
                    key: a.key,
                    name: a.name,
                    score: a.score,
                    alias: a.alias,
                    icon: root.windows ? String(root.windows.iconFor(a.key)) : ""
                }));
    }

    function select(index) {
        if (root.flat.length === 0) {
            root.selectedId = "";
            return;
        }
        var i = Math.max(0, Math.min(root.flat.length - 1, index));
        root.selectedId = root.flat[i].id;
    }

    function selectedIndex() {
        for (var i = 0; i < root.flat.length; i++)
            if (root.flat[i].id === root.selectedId)
                return i;
        return 0;
    }

    function move(delta) {
        root.touched = true;
        root.select(root.selectedIndex() + delta);
    }

    // Selection follows the result list: keep the user's choice once they have
    // moved it, otherwise snap back to the first row.
    onFlatChanged: root.select(S.mergeSelection(root.selectedId, root.flat, root.touched))

    function activate(item, reveal) {
        if (!item)
            return;
        var p = item.payload;
        if (item.kind === "app")
            root.launcher.activate(p);
        else if (item.kind === "clip")
            root.clipboard.copy(p);
        else if (item.kind === "pane")
            Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", p]);
        else if (item.kind === "clipoff")
            Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "privacy"]);
        else if (item.kind === "maths")
            Quickshell.execDetached(["wl-copy", p]);
        else if (item.kind === "file")
            Quickshell.execDetached(reveal ? ["nautilus", "--select", p] : ["gio", "open", p]);
        else if (item.kind === "url" || item.kind === "web")
            Quickshell.execDetached(["firefox", "--new-tab", p]);
        root.open = false;
    }

    visible: root.open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-spotlight"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Calculator {
        id: calculator
    }
    FileSearch {
        id: fileSearch
    }

    // Click outside the card closes.
    MouseArea {
        anchors.fill: parent
        onClicked: root.open = false
    }

    GlassModule {
        id: card
        x: Math.round((parent.width - width) / 2)
        y: Math.round(root.height * Tokens.spotlightTopFraction)
        width: Tokens.spotlightWidth
        height: content.implicitHeight + Tokens.spotlightPadding * 2
        radius: Tokens.spotlightRadius
        color: Tokens.menuTint

        // Swallow clicks so they do not reach the closing area behind.
        MouseArea {
            anchors.fill: parent
        }

        FocusScope {
            anchors.fill: parent
            focus: root.open

            Column {
                id: content
                x: Tokens.spotlightPadding
                y: Tokens.spotlightPadding
                width: parent.width - Tokens.spotlightPadding * 2

                Item {
                    width: parent.width
                    height: Tokens.spotlightFieldHeight

                    TextInput {
                        id: field
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.spotlightRowPadding
                        anchors.rightMargin: Tokens.spotlightRowPadding
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.textPrimary
                        selectionColor: Tokens.spotlightSelectionColor
                        selectedTextColor: Tokens.spotlightSelectedText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.spotlightFieldFont
                        clip: true
                        focus: true

                        onTextChanged: {
                            // Reset first: the result rebuilds below read it.
                            root.touched = false;
                            root.select(0);
                            root.refreshApps();
                            if (root.clipboard && C.trigger(field.text) !== null)
                                root.clipboard.refresh();
                            calculator.query(field.text);
                            fileSearch.query(field.text);
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Down) {
                                root.move(1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.move(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.activate(root.flat[root.selectedIndex()], (event.modifiers & Qt.ControlModifier) !== 0);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Escape) {
                                root.open = false;
                                event.accepted = true;
                            }
                        }

                        Text {
                            visible: field.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Spotlight Search"
                            color: Tokens.textSecondary
                            font: field.font
                        }
                    }
                }

                Repeater {
                    model: root.sections

                    delegate: Column {
                        id: section
                        required property var modelData
                        required property int index
                        width: content.width

                        Text {
                            width: parent.width
                            height: Tokens.spotlightSectionHeight
                            leftPadding: Tokens.spotlightRowPadding
                            verticalAlignment: Text.AlignBottom
                            text: section.modelData.title
                            color: Tokens.textSecondary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.spotlightSectionFont
                            font.weight: Font.DemiBold
                        }

                        Repeater {
                            model: section.modelData.items

                            delegate: ResultRow {
                                id: row
                                required property var modelData
                                width: section.width
                                item: row.modelData
                                topHit: section.modelData.title === "Top Hit"
                                selected: row.modelData.id === root.selectedId
                                onHovered: {
                                    root.touched = true;
                                    root.selectedId = row.modelData.id;
                                }
                                onActivated: root.activate(row.modelData, false)
                            }
                        }
                    }
                }
            }
        }
    }
}
