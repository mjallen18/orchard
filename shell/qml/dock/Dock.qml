pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import Qt.labs.folderlistmodel
import ".."
import "../controlcentre"
import "../bar"
import "../lib/dock.js" as D

// The Dock: a glass slab along the bottom edge. The layer surface is sized
// for the fully magnified icons and tooltip up front, so scaling never
// resizes it; input is limited to the slab through `mask`.
PanelWindow {
    id: root

    property var windows: null
    property var dockState: null
    readonly property bool autohide: dockState ? dockState.autohide : false
    readonly property bool magnify: dockState ? dockState.magnify : false
    readonly property int iconSize: dockState ? dockState.iconSize : Tokens.dockIconSize
    readonly property int thumbWidth: Math.round(Tokens.dockThumbWidth * iconSize / Tokens.dockIconSize)

    // `x` is the icon centre in screen coordinates (the surface spans the width).
    signal menuRequested(var app, real x)

    readonly property var sec: D.sections(dockState ? dockState.pins : [], windows ? windows.windows : [])
    // Replaced only when its content changes, so delegates (hover, bounce)
    // survive the frequent window refreshes.
    property var items: []
    property string itemsJson: ""
    property var launcher: null

    readonly property int slabHeight: Tokens.dockPadding * 2 + root.iconSize + Tokens.dockDotGap + Tokens.dockDotSize
    readonly property real headroom: Math.max(
        (Tokens.dockMagnifyScale - 1) * root.iconSize,
        Tokens.dockBounceHeight) + Tokens.dockTooltipGap + Tokens.dockTooltipHeight
    property bool shown: true
    // Pointer x in screen coordinates while over the Dock.
    property real pointerX: 0
    readonly property var rest: D.restCentres(items, root.iconSize, Tokens.dockSeparatorWidth, Tokens.dockSpacing, root.thumbWidth)

    color: "transparent"
    implicitHeight: slabHeight + Tokens.dockBottomGap + headroom
    exclusiveZone: autohide ? 0 : slabHeight + Tokens.dockBottomGap
    WlrLayershell.namespace: "orchard-dock"
    anchors {
        bottom: true
        left: true
        right: true
    }
    mask: Region { item: maskItem }

    function refreshItems() {
        var next = D.layoutItems(root.sec, true);
        var json = JSON.stringify(next);
        if (json !== root.itemsJson) {
            root.itemsJson = json;
            root.items = next;
        }
    }
    onSecChanged: refreshItems()
    Component.onCompleted: refreshItems()

    function run(lua) {
        if (lua)
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    // Hyprland's Wayland toplevel for a window address, or null.
    function toplevelFor(address) {
        // qmllint disable missing-property
        var tls = Hyprland.toplevels.values;
        // qmllint enable missing-property
        for (var i = 0; i < tls.length; i++) {
            var a = String(tls[i].address);
            if (a.indexOf("0x") !== 0)
                a = "0x" + a;
            if (a === address)
                return tls[i].wayland;
        }
        return null;
    }

    // Workspace id the Dock's own monitor shows; the focused one as fallback.
    function currentWorkspaceId() {
        // qmllint disable missing-property
        var m = root.screen ? Hyprland.monitorFor(root.screen) : null;
        var w = (m && m.activeWorkspace) ? m.activeWorkspace : Hyprland.focusedWorkspace;
        // qmllint enable missing-property
        return w ? w.id : null;
    }

    function restore(address) {
        var ws = root.currentWorkspaceId();
        if (ws === null)
            return;
        root.run(D.restoreLua(address, ws));
    }

    // Trash/files under the XDG data dir. FolderListModel doesn't watch a
    // directory that doesn't exist yet, so it is created once first.
    readonly property string trashDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share"))
        + "/Trash/files"
    Process {
        running: true
        command: ["mkdir", "-p", root.trashDir]
        onExited: trashFiles.folder = Qt.resolvedUrl("file://" + encodeURI(root.trashDir).replace(/#/g, "%23"))
    }

    FolderListModel {
        id: trashFiles
        showHidden: true
        showDirs: true
        showDotAndDotDot: false
    }

    ConfirmSheet {
        id: trashSheet
        screen: root.screen
        title: "Empty the Trash?"
        button: "Empty Trash"
        onConfirmed: Quickshell.execDetached(["gio", "trash", "--empty"])
    }

    function activate(app) {
        if (!root.launcher)
            return;
        // A running app whose workspace is unknown does nothing, as before.
        if (app.running && app.hidden && root.currentWorkspaceId() === null)
            return;
        root.launcher.activate(app.key, root.currentWorkspaceId());
    }

    readonly property bool hovered: maskHover.hovered
    // The Dock stays shown while the pointer is on it or its menu is open.
    readonly property bool engaged: hovered || dockMenu.open || dragKey !== ""

    // Drag state: the model only changes on drop.
    property string dragKey: ""
    property string dragIcon: ""
    property bool dragPinned: false
    property bool dragRunning: false
    // After a drop the icon under the pointer changed without motion.
    property bool tipQuiet: false
    // Bright wallpaper strip under the Dock: dark dots and dividers.
    property bool inkDark: false
    property real dragX: 0
    property real dragY: 0
    // Insertion index among the other pinned icons; -1 outside the pinned area.
    property int dropIdx: -1
    readonly property int dragIndex: {
        for (var i = 0; i < items.length; i++)
            if (items[i].kind === "app" && items[i].app.key === dragKey)
                return i;
        return -1;
    }
    readonly property real restLeft: scene.width / 2 - rest.total / 2
    // Pinned area in screen x: the row start up to the pinned|running
    // separator (or the row end), at least one icon wide.
    readonly property real areaLeft: restLeft
    readonly property real areaRight: {
        var n = sec.pinned.length;
        // centres[n] is the pinned|running separator (or the first trailing
        // item); past the row end when nothing follows the pinned icons.
        var r = n < rest.centres.length ? rest.centres[n] : rest.total;
        return restLeft + Math.max(r, root.iconSize);
    }

    function pinnedCentres() {
        var out = [];
        for (var i = 0; i < sec.pinned.length; i++)
            if (i !== dragIndex)
                out.push(restLeft + rest.centres[i]);
        return out;
    }
    function dropKind() {
        return D.classifyDrop(dragX, dragY, slab.y, root.iconSize, areaLeft, areaRight, dragPinned);
    }
    function dragMove(x, y) {
        dragX = x;
        dragY = y;
        var k = dropKind();
        dropIdx = (k === "reorder" || k === "pin") ? D.dropIndex(x, pinnedCentres()) : -1;
    }
    function dragEnd() {
        if (dragKey === "" || !dockState)
            return;
        var k = dropKind();
        var pins = dockState.pins;
        if (k === "reorder")
            dockState.setPins(D.reorder(pins, pins.indexOf(dragKey), dropIdx));
        else if (k === "pin")
            dockState.setPins(D.pin(pins, dragKey, dropIdx));
        else if (k === "unpin") {
            dockState.setPins(D.unpin(pins, dragKey));
            // A running app reappears in the running section, so no poof.
            if (!dragRunning)
                poof.restart();
        }
        dragKey = "";
        dropIdx = -1;
        tipQuiet = true;
    }
    // Interrupted drag (cancelled grab, delegate gone): change nothing.
    function dragAbort() {
        dragKey = "";
        dropIdx = -1;
        tipQuiet = true;
    }
    // Delegates are rebuilt when items change, losing the active drag.
    onItemsChanged: if (dragKey !== "") dragAbort()
    onMenuRequested: (app, x) => dockMenu.show(app, x)

    DockMenu {
        id: dockMenu
        screen: root.screen
        windows: root.windows
        dockState: root.dockState
        slabHeight: root.slabHeight
        workspaceId: root.currentWorkspaceId()
        onLaunchRequested: key => root.launcher && root.launcher.launch(key)
    }

    onEngagedChanged: {
        if (engaged) {
            hideTimer.stop();
            shown = true;
        } else if (autohide) {
            hideTimer.restart();
        }
    }
    onShownChanged: {
        if (shown && autohide && !engaged)
            hideTimer.restart();
    }
    onAutohideChanged: {
        if (!autohide) {
            hideTimer.stop();
            shown = true;
        } else if (!engaged)
            hideTimer.restart();
    }
    Timer {
        id: hideTimer
        interval: Tokens.dockAutohideMs
        onTriggered: root.shown = false
    }

    // Surface-sized scene; everything below is positioned inside it.
    Item {
        id: scene
        anchors.fill: parent

        // The one hover source. It sits on the scene, an ancestor of the slab
        // and icons, so their own hover handling can't end it; the layer
        // mask already limits which pointer positions reach the surface.
        HoverHandler {
            id: maskHover
            onPointChanged: {
                root.pointerX = point.scenePosition.x;
                root.tipQuiet = false;
            }
        }

        // Input region for the surface. Shown: from the
        // slab top (plus the magnified icons' extra height) down to the screen
        // edge, so the bottom gap counts as "on the Dock". Hidden: only the
        // edge strip.
        Item {
            id: maskItem
            readonly property real extra: (root.shown && root.magnify)
                ? (Tokens.dockMagnifyScale - 1) * root.iconSize : 0
            x: root.shown ? slab.x : 0
            width: root.shown ? slab.width : scene.width
            height: (root.shown ? root.slabHeight + Tokens.dockBottomGap : Tokens.dockTriggerHeight) + extra
            y: scene.height - height
        }

        // The lifted icon, clamped to the surface; fades out on unpin.
        Image {
            id: lifted
            z: 1
            visible: root.dragKey !== "" || poof.running
            width: root.iconSize
            height: width
            source: root.dragIcon
            fillMode: Image.PreserveAspectFit
            x: D.clamp(root.dragX - width / 2, 0, scene.width - width)
            y: D.clamp(root.dragY - height / 2, 0, scene.height - height)
        }
        NumberAnimation {
            id: poof
            target: lifted
            property: "opacity"
            from: 1
            to: 0
            duration: Tokens.dockPoofMs
            onStopped: lifted.opacity = 1
        }

        GlassModule {
            id: slab
            radius: Tokens.dockRadius
            height: root.slabHeight
            width: row.width + Tokens.dockPadding * 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: scene.height - height - Tokens.dockBottomGap
                + (root.shown ? 0 : height + Tokens.dockBottomGap)
            Behavior on y {
                NumberAnimation {
                    duration: Tokens.animMed
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.easing.concat([1, 1])
                }
            }

            Row {
                id: row
                x: Tokens.dockPadding
                y: Tokens.dockPadding
                spacing: Tokens.dockSpacing

                Repeater {
                    model: root.items

                    delegate: Item {
                        id: cell
                        required property int index
                        required property var modelData
                        readonly property bool isSep: modelData.kind === "sep"
                        readonly property bool isApp: modelData.kind === "app"
                        readonly property bool isMin: modelData.kind === "min"
                        readonly property bool isTrash: modelData.kind === "trash"
                        // Un-magnified centre in screen x (the slab is centred).
                        readonly property real restX: scene.width / 2 - root.rest.total / 2 + root.rest.centres[index]
                        readonly property real mag: (root.magnify && root.hovered && root.dragKey === "" && (isApp || isTrash))
                            ? D.magnify(Math.abs(root.pointerX - restX) / (root.iconSize + Tokens.dockSpacing),
                                Tokens.dockMagnifyScale, Tokens.dockMagnifyRange)
                            : 1

                        width: isSep ? Tokens.dockSeparatorWidth
                            : (isMin ? root.thumbWidth : (isTrash ? (trashLoader.status === Loader.Ready ? trashLoader.implicitWidth : root.iconSize) : dockIcon.width))
                        height: root.iconSize + Tokens.dockDotGap + Tokens.dockDotSize

                        // Pinned icons slide to open a gap at the drop index;
                        // the dragged icon's own slot stays as a hole.
                        readonly property bool isDragged: isApp && modelData.app.key === root.dragKey
                        readonly property int slot: {
                            if (isDragged || root.dropIdx < 0)
                                return index;
                            var np = root.sec.pinned.length;
                            if (index < np) {
                                var p = (root.dragIndex >= 0 && root.dragIndex < index) ? index - 1 : index;
                                return p < root.dropIdx ? p : p + 1;
                            }
                            // Pinning a running app: the rest of the row up to
                            // its old slot moves right so the hole closes.
                            if (!root.dragPinned && index < root.dragIndex)
                                return index + 1;
                            return index;
                        }
                        transform: Translate {
                            x: (cell.slot - cell.index) * (root.iconSize + Tokens.dockSpacing)
                            Behavior on x {
                                NumberAnimation {
                                    duration: Tokens.animMed
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Tokens.easing.concat([1, 1])
                                }
                            }
                        }

                        Rectangle {
                            visible: cell.isSep
                            width: Tokens.dockSeparatorWidth
                            height: Tokens.dockSeparatorHeight
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.inkDark ? Tokens.dockSeparatorColorDark : Tokens.dockSeparatorColor
                        }

                        DockIcon {
                            id: dockIcon
                            visible: cell.isApp
                            opacity: cell.isDragged ? 0 : 1
                            draggable: cell.isApp
                            onDragStarted: {
                                root.dragPinned = cell.modelData.app.pinned;
                                root.dragRunning = cell.modelData.app.running;
                                root.dragIcon = dockIcon.icon;
                                root.dragKey = cell.modelData.app.key;
                            }
                            onDragMoved: (x, y) => root.dragMove(x, y)
                            onDragEnded: root.dragEnd()
                            onDragCanceled: root.dragAbort()
                            tipQuiet: root.tipQuiet
                            inkDark: root.inkDark
                            key: cell.modelData.app ? cell.modelData.app.key : ""
                            icon: root.windows && cell.modelData.app ? root.windows.iconFor(cell.modelData.app.key) : ""
                            running: cell.modelData.app ? cell.modelData.app.running : false
                            bouncing: !!root.launcher && root.launcher.launching[key] !== undefined
                            magnification: cell.mag
                            iconSize: root.iconSize
                            label: {
                                var e = root.windows && cell.modelData.app ? root.windows.entry(cell.modelData.app.key) : null;
                                return e ? e.name : (cell.modelData.app ? cell.modelData.app.key : "");
                            }
                            onClicked: root.activate(cell.modelData.app)
                            onRightClicked: root.menuRequested(cell.modelData.app,
                                dockIcon.mapToItem(scene, dockIcon.width / 2, 0).x)
                        }

                        // Loaded only for its kind, so no capture exists for other cells.
                        Loader {
                            active: cell.isMin
                            sourceComponent: MinimizedTile {
                                window: cell.modelData.window
                                toplevel: root.toplevelFor(cell.modelData.window.address)
                                icon: root.windows ? root.windows.iconFor(cell.modelData.window.appKey) : ""
                                live: root.shown
                                iconSize: root.iconSize
                                onClicked: root.restore(cell.modelData.window.address)
                            }
                        }

                        Loader {
                            id: trashLoader
                            active: cell.isTrash
                            sourceComponent: TrashTile {
                                full: trashFiles.count > 0
                                magnification: cell.mag
                                iconSize: root.iconSize
                                onEmptyRequested: trashSheet.open = true
                            }
                        }
                    }
                }
            }
        }
    }
}
