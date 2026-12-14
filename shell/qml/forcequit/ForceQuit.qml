pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../lib/forcequit.js" as FQ
import "../lib/appmenu.js" as AppMenuLib

// Force Quit Applications (Cmd+Option+Esc, Apple menu): the running apps;
// pick one, confirm, and it gets SIGTERM, then SIGKILL if its windows are
// still there after FQ.GRACE_MS. A centred overlay layer
// (`orchard-forcequit`) like ConfirmSheet, with keyboard focus: arrows pick, Return quits, Escape
// cancels.
PanelWindow {
    id: root

    property var windows: null
    property bool open: false
    // appClass of the picked row, "" for none.
    property string selected: ""
    // Second step: "Do you want to force … to quit?".
    property bool confirming: false
    // appClass -> time of its SIGTERM, until it quits or is killed.
    property var pending: ({})

    readonly property var rows: FQ.apps(root.windows ? root.windows.windows : [], root.nameOf)
    readonly property var selectedRow: root.rows.find(r => r.appClass === root.selected) || null

    function nameOf(key, appClass) {
        var e = root.windows ? root.windows.entry(key) : null;
        return e && e.name ? e.name : AppMenuLib.displayName(appClass);
    }

    function show() {
        // Map on the monitor the user is working on.
        // qmllint disable missing-property
        var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        // qmllint enable missing-property
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++) {
            if (screens[i].name === name)
                root.screen = screens[i];
        }
        // Start on the front app, as macOS does.
        var front = (root.windows ? root.windows.windows : []).find(w => w.address === root.windows.focusedAddress);
        root.selected = FQ.keepSelection(root.rows, front ? front.appId : "");
        if (root.selected === "" && root.rows.length)
            root.selected = root.rows[0].appClass;
        root.confirming = false;
        root.open = true;
    }

    function step(delta) {
        var i = root.rows.findIndex(r => r.appClass === root.selected);
        var next = Math.max(0, Math.min(root.rows.length - 1, i + delta));
        if (root.rows.length)
            root.selected = root.rows[next].appClass;
    }

    function cancel() {
        if (root.confirming)
            root.confirming = false;
        else
            root.open = false;
    }

    function accept() {
        if (root.selected === "")
            return;
        if (!root.confirming) {
            root.confirming = true;
            return;
        }
        HyprActions.run([["terminate", root.selected]]);
        var p = Object.assign({}, root.pending);
        p[root.selected] = Date.now();
        root.pending = p;
        root.open = false;
    }

    onRowsChanged: {
        root.selected = FQ.keepSelection(root.rows, root.selected);
        if (root.selected === "")
            root.confirming = false;
    }

    // Escalation outlives the sheet: it keeps running after it closes.
    Timer {
        interval: 500
        repeat: true
        running: Object.keys(root.pending).length > 0
        onTriggered: {
            var r = FQ.escalate(root.pending, root.windows ? root.windows.windows : [], Date.now());
            HyprActions.run(r.kill.map(c => ["kill", c]));
            root.pending = r.pending;
        }
    }

    visible: open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-forcequit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // No anchors: the compositor centres an unanchored layer surface.
    implicitWidth: Tokens.forceQuitWidth
    implicitHeight: content.implicitHeight + Tokens.sheetPaddingTop + Tokens.sheetPadding

    component Button: Rectangle {
        id: btn
        property string text: ""
        property bool primary: false
        property bool enabled: true
        signal clicked
        width: parent.width
        height: Tokens.sheetButtonHeight
        radius: height / 2
        color: btn.primary ? Tokens.accent : Tokens.sheetButtonFill
        opacity: btn.enabled ? 1 : 0.4
        Text {
            anchors.centerIn: parent
            text: btn.text
            color: btn.primary ? Tokens.textOnAccent : Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.panelFontSize
            font.weight: Font.Medium
        }
        MouseArea {
            anchors.fill: parent
            enabled: btn.enabled
            onClicked: btn.clicked()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Tokens.sheetRadius
        color: Tokens.menuTint
        border.width: 1
        border.color: Tokens.ccRim

        FocusScope {
            anchors.fill: parent
            focus: root.open
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: root.accept()
            Keys.onEnterPressed: root.accept()
            Keys.onUpPressed: if (!root.confirming) root.step(-1)
            Keys.onDownPressed: if (!root.confirming) root.step(1)

            Column {
                id: content
                x: Tokens.sheetPadding
                y: Tokens.sheetPaddingTop
                width: parent.width - Tokens.sheetPadding * 2
                spacing: Tokens.sheetSpacing

                Text {
                    x: Tokens.sheetTextInset
                    width: parent.width - Tokens.sheetTextInset * 2
                    text: root.confirming && root.selectedRow
                        ? FQ.confirmTitle(root.selectedRow.name)
                        : "Force Quit Applications"
                    wrapMode: Text.Wrap
                    color: Tokens.textPrimary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.sheetTitleSize
                    font.weight: Font.Bold
                }

                Text {
                    x: Tokens.sheetTextInset
                    width: parent.width - Tokens.sheetTextInset * 2
                    text: root.confirming
                        ? "You will lose any unsaved changes."
                        : "If an app doesn't respond for a while, select its name and click Force Quit."
                    wrapMode: Text.Wrap
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.panelFontSize
                }

                Rectangle {
                    visible: !root.confirming
                    width: parent.width
                    height: Tokens.forceQuitListHeight
                    radius: Tokens.menuRadius
                    color: Tokens.forceQuitListFill
                    clip: true

                    ListView {
                        anchors.fill: parent
                        anchors.margins: Tokens.menuPaddingX
                        model: root.rows
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            width: ListView.view.width
                            height: Tokens.forceQuitRowHeight
                            radius: Tokens.menuItemRadius
                            color: row.modelData.appClass === root.selected ? Tokens.accent : "transparent"

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Tokens.menuItemPaddingX / 2
                                spacing: Tokens.menuItemPaddingX / 2
                                Image {
                                    width: Tokens.forceQuitIconSize
                                    height: Tokens.forceQuitIconSize
                                    sourceSize: Qt.size(width, height)
                                    source: root.windows ? root.windows.iconFor(row.modelData.key) : ""
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.modelData.name
                                    color: row.modelData.appClass === root.selected ? Tokens.textOnAccent : Tokens.textPrimary
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: Tokens.panelFontSize
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.selected = row.modelData.appClass
                                onDoubleClicked: root.accept()
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Tokens.sheetButtonGap

                    Button {
                        text: "Force Quit"
                        primary: true
                        enabled: root.selected !== ""
                        onClicked: root.accept()
                    }
                    Button {
                        text: "Cancel"
                        onClicked: root.cancel()
                    }
                }
            }
        }
    }
}
