.pragma library

// Flattens a menu model for display. An item with `children` is a submenu;
// when its label equals `expanded` its children follow it inline (depth 1),
// which is how the Apple menu's System Settings entry opens.
function flatten(model, expanded) {
    var rows = [];
    for (var i = 0; i < model.length; i++) {
        var item = model[i];
        var has = !!item.children && item.children.length > 0;
        var open = has && item.label === expanded;
        rows.push({ item: item, depth: 0, hasChildren: has, expanded: open });
        if (open) {
            for (var j = 0; j < item.children.length; j++)
                rows.push({ item: item.children[j], depth: 1, hasChildren: false, expanded: false });
        }
    }
    return rows;
}

// Clicking a submenu header toggles it; any other label collapses nothing.
function toggleExpanded(expanded, label) {
    return expanded === label ? "" : label;
}

// What a click on a menu-bar extra (tray item) does: "menu", "activate" or
// "secondary". As on macOS, left and right click both open the item's menu
// when it has one. Most items (Electron apps, Ayatana indicators) don't set
// ItemIsMenu yet ignore Activate, so activating on left click did nothing.
function trayClick(button, hasMenu) {
    if (button === "middle")
        return "secondary";
    return hasMenu ? "menu" : "activate";
}

// True when any item (submenus included) is checkable, so the menu reserves
// a checkmark column.
function hasCheckable(model) {
    for (var i = 0; i < (model || []).length; i++) {
        var it = model[i];
        if (it.checked === true || it.checked === false)
            return true;
        if (it.children && hasCheckable(it.children))
            return true;
    }
    return false;
}

// A dbusmenu label without its access-key markers: "_" marks the key and
// "__" is a literal underscore.
function trayLabel(text) {
    return String(text || "").replace(/__|_/g, function (m) { return m === "__" ? "_" : ""; });
}

// MenuSurface items from tray menu entries, as plain snapshots:
// { text, enabled, isSeparator, buttonType (0 none, 1 check, 2 radio),
//   checkState (Qt.CheckState: 2 checked), children: [snapshots], ref }.
// The entry itself rides in the action so a click can trigger it.
function trayModel(entries) {
    return (entries || []).map(function (e) {
        if (e.isSeparator)
            return { label: "", separator: true, action: null };
        var item = { label: trayLabel(e.text), separator: false, action: { entry: e.ref } };
        if (!e.enabled)
            item.disabled = true;
        if (e.buttonType === 1 || e.buttonType === 2)
            item.checked = e.checkState === 2;
        if (e.children && e.children.length)
            item.children = trayModel(e.children);
        return item;
    });
}

// Whether a toggle may open a panel that closed at `closedAt`. A panel's
// Hyprland focus grab closes it on the press of a click outside it, which
// includes the bar button that toggles it; that button's click then comes
// in just after and must leave the panel closed instead of reopening it.
function reopenAllowed(closedAt, now, guardMs) {
    return now - closedAt >= guardMs;
}
