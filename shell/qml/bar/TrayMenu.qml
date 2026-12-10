pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../lib/menu.js" as MenuLib

// A tray item's (StatusNotifierItem) menu drawn as an Orchard menu. Quickshell
// can only show these as platform menus in QApplication mode, which would not
// look like the rest of the bar; QsMenuOpener reads the entries instead.
// Submenus one level deep expand inline, like the Apple menu.
MenuSurface {
    id: root

    property var trayItem: null
    // When the menu last closed: a click on the item that closed it (the
    // focus grab clears first) must not reopen it.
    property real _closedAt: 0
    // The item's left edge in window coordinates.
    property real _itemX: 0

    onOpenChanged: if (!open)
        _closedAt = Date.now()

    // Opens `item`'s menu under the item's left edge `x`, or closes it.
    function toggleFor(item, x) {
        if (open && trayItem === item) {
            open = false;
            return;
        }
        if (!open && trayItem === item && Date.now() - _closedAt < 300)
            return;
        trayItem = item;
        _itemX = x;
        rebuild();
        open = true;
    }

    // Under the item, kept on screen; rerun as the width follows the entries.
    function place() {
        var sw = root.screen ? root.screen.width : _itemX + implicitWidth;
        anchorX = Math.max(Tokens.barPaddingX,
            Math.min(_itemX - Tokens.menuPaddingX, sw - implicitWidth - Tokens.barPaddingX));
    }

    function snapshot(entry, sub) {
        var kids = [];
        if (entry.hasChildren && sub) {
            // qmllint disable missing-property
            var vals = sub.children.values;
            // qmllint enable missing-property
            for (var i = 0; i < vals.length; i++)
                kids.push(root.snapshot(vals[i], null));
        }
        return {
            text: entry.text,
            enabled: entry.enabled,
            isSeparator: entry.isSeparator,
            buttonType: entry.buttonType,
            checkState: entry.checkState,
            children: kids,
            ref: entry
        };
    }

    function rebuild() {
        // qmllint disable missing-property
        var vals = opener.children.values;
        // qmllint enable missing-property
        var out = [];
        for (var i = 0; i < vals.length; i++)
            out.push(root.snapshot(vals[i], subs.objectAt(i)));
        var m = MenuLib.trayModel(out);
        var widest = 0;
        var walk = function (items, depth) {
            items.forEach(function (it) {
                if (!it.separator)
                    widest = Math.max(widest, metrics.advanceWidth(it.label) + depth * Tokens.submenuIndent
                        + (it.children ? Tokens.menuItemPaddingX * 2 : 0));
                if (it.children)
                    walk(it.children, depth + 1);
            });
        };
        walk(m, 0);
        var gutter = MenuLib.hasCheckable(m) ? Tokens.menuCheckGutter : 0;
        root.contentWidth = Math.max(Tokens.menuMinWidth,
            Math.min(Tokens.menuMaxWidth, Math.ceil(widest) + gutter + Tokens.menuItemPaddingX * 2));
        root.model = m;
        root.place();
    }

    // Entries load over D-Bus after the opener is set and can change while
    // the menu is up (e.g. Claude's usage lines); rebuild on each change.
    function scheduleRebuild() {
        rebuildTimer.restart();
    }

    onActivated: action => {
        if (action && action.entry)
            action.entry.triggered();
    }

    FontMetrics {
        id: metrics
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.panelFontSize
    }

    QsMenuOpener {
        id: opener
        menu: root.trayItem ? root.trayItem.menu : null
        onChildrenChanged: root.scheduleRebuild()
    }

    // One opener per top-level entry; only submenu entries get a menu.
    Instantiator {
        id: subs
        model: opener.children
        delegate: QsMenuOpener {
            required property var modelData
            menu: modelData.hasChildren ? modelData : null
        }
        onObjectAdded: function (i: int, o: var): void {
            // qmllint disable missing-property
            o.childrenChanged.connect(root.scheduleRebuild);
            // qmllint enable missing-property
            root.scheduleRebuild();
        }
        onObjectRemoved: root.scheduleRebuild()
    }

    Timer {
        id: rebuildTimer
        interval: 16
        onTriggered: if (root.trayItem)
            root.rebuild()
    }
}
