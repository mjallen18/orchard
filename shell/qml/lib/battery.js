.pragma library

// Low-battery warnings (services/BatteryWarning.qml). No QML types, so it
// is unit-tested.

// Percentages that warn while discharging, highest first.
var LEVELS = [10, 5];

// What to do for a battery at `percent` (-1 when there is none). `warned` is
// the lowest level already warned about since the last charge (101 = none).
// Returns { level, warned }: level is the warning to show now (0 = none).
// Only the lowest level crossed is shown, so starting at 4% warns once;
// charging re-arms every level.
function lowBattery(percent, discharging, warned) {
    if (!discharging || percent < 0)
        return { level: 0, warned: 101 };
    var level = 0;
    LEVELS.forEach(function (l) {
        if (percent <= l && l < warned)
            level = l;
    });
    return { level: level, warned: level ? level : warned };
}

// The notification for a warning level: { title, body, urgency }.
function warning(level) {
    if (level <= 5)
        return {
            title: "Low Battery",
            body: "5% of battery remains. The computer will sleep soon unless it is plugged in.",
            urgency: "critical"
        };
    return {
        title: "Low Battery",
        body: level + "% of battery remains. Connect to power soon.",
        urgency: "normal"
    };
}
