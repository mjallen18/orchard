pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import ".."
import "../lib/missioncontrol.js" as MC
import "../lib/dock.js" as D

// Mission Control for one screen: the current desktop's windows spread into a
// grid, and a Spaces bar of every desktop on this monitor along the top.
// Thumbnails are captured once when it opens (live: false), not streamed.
PanelWindow {
    id: root

    property var windows: null
    property url wallpaperUrl: ""
    property bool open: false
    // Thumbnails sit in the grid while true; they fly between their real
    // places and the grid as it flips.
    property bool expanded: false
    // Fade everything out instead of flying back (leaving for another desktop).
    property bool leaving: false
    property string pendingLua: ""

    // Snapshot taken on open.
    property var mon: ({ x: 0, y: 0, w: 1, h: 1 })
    property int currentWs: 0
    property var wins: []
    property var slots: ({})
    property var spaces: []
    property int newId: 1
    property string hovered: ""

    // qmllint disable missing-property
    readonly property var monitor: Hyprland.monitorFor(root.screen)
    // qmllint enable missing-property

    visible: root.open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "orchard-missioncontrol"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property real spaceH: Math.round(Tokens.mcSpaceWidth * root.mon.h / root.mon.w)

    function addr(tl) {
        var a = String(tl.address);
        return a.indexOf("0x") === 0 ? a : "0x" + a;
    }

    // Reads Hyprland's state into the snapshot; false when there is no monitor.
    function gather() {
        var m = root.monitor;
        if (!m)
            return false;
        var mon = {
            x: m.x,
            y: m.y,
            w: Math.round(m.width / m.scale),
            h: Math.round(m.height / m.scale)
        };
        var ws = m.activeWorkspace ? m.activeWorkspace.id : 0;
        // qmllint disable missing-property
        var tls = Hyprland.toplevels.values;
        var wsList = Hyprland.workspaces.values;
        // qmllint enable missing-property
        var perWs = {};
        var cur = [];
        for (var i = 0; i < tls.length; i++) {
            var o = tls[i].lastIpcObject || {};
            if (!o.at || !o.size || !o.workspace || o.hidden)
                continue;
            var wid = o.workspace.id;
            if (!MC.isNormal(wid) || o.monitor !== m.id)
                continue;
            var item = {
                key: root.addr(tls[i]),
                toplevel: tls[i],
                x: o.at[0] - mon.x,
                y: o.at[1] - mon.y,
                w: o.size[0],
                h: o.size[1],
                title: o.title || "",
                appId: o.class || o.initialClass || "",
                recency: o.focusHistoryID === undefined ? 1000 : o.focusHistoryID
            };
            (perWs[wid] = perWs[wid] || []).push(item);
            if (wid === ws)
                cur.push(item);
        }
        // Least recent first, so the most recent window is drawn on top.
        var byRecency = function (a, b) {
            return b.recency - a.recency;
        };
        cur.sort(byRecency);

        var ids = MC.spaces(wsList.map(function (w) {
            return { id: w.id, monitor: w.monitor ? w.monitor.name : "" };
        }), m.name);
        if (MC.isNormal(ws) && ids.indexOf(ws) < 0)
            ids.push(ws);
        ids.sort(function (a, b) {
            return a - b;
        });
        var thumb = { w: Tokens.mcSpaceWidth, h: Math.round(Tokens.mcSpaceWidth * mon.h / mon.w) };
        root.spaces = ids.map(function (id, i) {
            return {
                id: id,
                label: MC.desktopLabel(i),
                wins: (perWs[id] || []).slice().sort(byRecency).map(function (w) {
                    return { toplevel: w.toplevel, rect: MC.miniRect({ x: w.x + mon.x, y: w.y + mon.y, w: w.w, h: w.h }, mon, thumb) };
                })
            };
        });
        root.newId = MC.newSpaceId(wsList.map(function (w) {
            return w.id;
        }));

        var top = Tokens.mcSpacesTop + thumb.h + Tokens.mcSpaceLabelGap + Tokens.mcSpaceLabelSize + 4 + Tokens.mcAreaTopGap;
        var area = {
            x: Tokens.mcSideMargin,
            y: top,
            w: mon.w - Tokens.mcSideMargin * 2,
            h: mon.h - top - Tokens.mcBottomMargin
        };
        var placed = MC.layout(cur, area, Tokens.mcGap, Tokens.mcMaxScale);
        var slots = {};
        placed.forEach(function (r) {
            slots[r.key] = r;
        });

        root.mon = mon;
        root.currentWs = ws;
        root.slots = slots;
        root.wins = cur;
        return true;
    }

    function show() {
        if (root.open || !root.gather())
            return;
        root.hovered = "";
        root.leaving = false;
        root.expanded = false;
        root.pendingLua = "";
        root.open = true;
        // One frame at the windows' real places first, so the move animates.
        expandTimer.restart();
    }

    // Closes, then runs lua once the thumbnails are back (or faded out).
    function dismiss(lua, fade) {
        if (!root.open || closeTimer.running)
            return;
        expandTimer.stop();
        root.pendingLua = lua || "";
        root.leaving = fade === true;
        root.expanded = false;
        closeTimer.restart();
    }

    function toggle() {
        if (root.open)
            root.dismiss("", false);
        else
            root.show();
    }

    function pick(key) {
        root.dismiss(D.focusLua(key), false);
    }

    function switchTo(id) {
        if (id === root.currentWs) {
            root.dismiss("", false);
            return;
        }
        root.dismiss(MC.switchLua(id), true);
    }

    Timer {
        id: expandTimer
        interval: 30
        onTriggered: root.expanded = true
    }

    Timer {
        id: closeTimer
        interval: Tokens.animMed
        onTriggered: {
            var lua = root.pendingLua;
            root.pendingLua = "";
            root.open = false;
            root.wins = [];
            root.spaces = [];
            if (lua !== "")
                Quickshell.execDetached(["hyprctl", "eval", lua]);
        }
    }

    component Glide: NumberAnimation {
        duration: Tokens.animMed
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.easing.concat([1, 1])
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        focus: root.open
        Keys.onEscapePressed: root.dismiss("", false)
        Keys.onReturnPressed: if (root.hovered !== "")
            root.pick(root.hovered)

        // Backdrop: the wallpaper again (it covers the real windows, which the
        // thumbnails start on top of), slightly darkened.
        Item {
            id: backdrop
            anchors.fill: parent
            opacity: root.expanded ? 1 : 0
            Behavior on opacity {
                Glide {}
            }

            Rectangle {
                anchors.fill: parent
                color: "#1c1c1e"
            }
            Image {
                anchors.fill: parent
                source: root.wallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }
            Rectangle {
                anchors.fill: parent
                color: Tokens.mcScrim
            }
        }

        // A click on empty space closes.
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss("", false)
        }

        // Spaces bar.
        Row {
            id: spacesRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.expanded ? Tokens.mcSpacesTop : Tokens.mcSpacesTop - 20
            spacing: Tokens.mcSpaceGap
            opacity: root.expanded ? 1 : 0
            Behavior on opacity {
                Glide {}
            }
            Behavior on y {
                Glide {}
            }

            Repeater {
                model: root.spaces

                delegate: Column {
                    id: space
                    required property var modelData
                    readonly property bool current: space.modelData.id === root.currentWs
                    spacing: Tokens.mcSpaceLabelGap

                    Item {
                        width: Tokens.mcSpaceWidth
                        height: root.spaceH
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: root.wallpaperUrl
                            sourceSize.width: Tokens.mcSpaceWidth * 2
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        Repeater {
                            model: space.modelData.wins

                            delegate: ScreencopyView {
                                id: mini
                                required property var modelData
                                x: mini.modelData.rect.x
                                y: mini.modelData.rect.y
                                width: mini.modelData.rect.w
                                height: mini.modelData.rect.h
                                captureSource: mini.modelData.toplevel.wayland
                                live: false
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            radius: Tokens.mcSpaceRadius
                            border.width: space.current ? Tokens.mcHoverRing : 1
                            border.color: space.current ? Tokens.textPrimary : Tokens.ccRim
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.switchTo(space.modelData.id)
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: space.modelData.label
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.mcSpaceLabelSize
                        font.weight: space.current ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }

        // Add a desktop.
        Rectangle {
            x: parent.width - Tokens.mcSideMargin - width
            y: Tokens.mcSpacesTop + Math.round((root.spaceH - height) / 2)
            width: Tokens.mcPlusSize
            height: Tokens.mcPlusSize
            radius: Tokens.mcSpaceRadius
            color: plusArea.containsMouse ? Tokens.sheetButtonFill : "transparent"
            border.width: 1
            border.color: Tokens.ccRim
            opacity: root.expanded ? 1 : 0
            Behavior on opacity {
                Glide {}
            }

            Text {
                anchors.centerIn: parent
                text: "+"
                color: Tokens.textPrimary
                font.family: Tokens.fontFamily
                font.pixelSize: 24
            }
            MouseArea {
                id: plusArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.switchTo(root.newId)
            }
        }

        // The current desktop's windows.
        Repeater {
            model: root.wins

            delegate: Item {
                id: thumb
                required property var modelData
                readonly property var slot: root.slots[thumb.modelData.key] || thumb.modelData
                readonly property bool hot: root.hovered === thumb.modelData.key && root.expanded

                x: root.expanded ? thumb.slot.x : thumb.modelData.x
                y: root.expanded ? thumb.slot.y : thumb.modelData.y
                width: root.expanded ? thumb.slot.w : thumb.modelData.w
                height: root.expanded ? thumb.slot.h : thumb.modelData.h
                opacity: root.leaving ? 0 : 1
                z: thumb.hot ? 1 : 0

                Behavior on x {
                    Glide {}
                }
                Behavior on y {
                    Glide {}
                }
                Behavior on width {
                    Glide {}
                }
                Behavior on height {
                    Glide {}
                }
                Behavior on opacity {
                    Glide {}
                }

                ScreencopyView {
                    anchors.fill: parent
                    captureSource: thumb.modelData.toplevel.wayland
                    live: false
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -Tokens.mcHoverRing - 1
                    radius: Tokens.mcHoverRadius
                    color: "transparent"
                    border.width: Tokens.mcHoverRing
                    border.color: Tokens.accent
                    visible: thumb.hot
                }

                Rectangle {
                    visible: thumb.hot && thumb.modelData.title !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: Tokens.mcTitleGap
                    width: Math.min(titleText.implicitWidth + 20, Math.max(parent.width, 200))
                    height: titleText.implicitHeight + 8
                    radius: height / 2
                    color: Qt.rgba(0, 0, 0, 0.55)

                    Text {
                        id: titleText
                        anchors.centerIn: parent
                        width: parent.width - 20
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: thumb.modelData.title
                        color: Tokens.textPrimary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.panelFontSize
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.hovered = thumb.modelData.key
                    onExited: if (root.hovered === thumb.modelData.key)
                        root.hovered = ""
                    onClicked: root.pick(thumb.modelData.key)
                }
            }
        }
    }
}
