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
