.pragma library

// Menu-bar items start at startX and are laid out left to right. Items that
// would reach the notch are hidden (macOS behaviour). The first item is
// always shown; if it alone is too long it is elided to end at the notch.
// Returns { visible: number of leading items to show, elideFirstTo: width|null }.
function fitBeforeNotch(startX, widths, spacing, notchLeft) {
    var x = startX;
    var visible = 0;
    for (var i = 0; i < widths.length; i++) {
        var end = x + (i === 0 ? 0 : spacing) + widths[i];
        if (end > notchLeft) {
            if (i === 0)
                return { visible: 1, elideFirstTo: notchLeft - startX };
            break;
        }
        x = end;
        visible++;
    }
    return { visible: visible, elideFirstTo: null };
}

// The notch extent for a screen, or null when that screen has none.
function notchFor(screenName, notchOutput, left, right) {
    if (notchOutput === "" || screenName !== notchOutput)
        return null;
    return { left: left, right: right };
}
