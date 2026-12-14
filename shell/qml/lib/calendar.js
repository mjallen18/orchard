.pragma library

// Notification Centre's Calendar widget: the month grid. No QML types, so it
// is unit-tested.

// The weeks of `month` (0-11) in `year`, each 7 cells long, starting on
// `firstDay` (0 = Sunday ... 6 = Saturday, as Qt.locale().firstDayOfWeek;
// 7 also means Sunday). A cell is { day, today }: day 0 is a blank before
// the 1st or after the last day. `today` is a Date, or null.
function monthGrid(year, month, firstDay, today) {
    var lead = (new Date(year, month, 1).getDay() - firstDay % 7 + 7) % 7;
    var count = new Date(year, month + 1, 0).getDate();
    var isThisMonth = today && today.getFullYear() === year && today.getMonth() === month;
    var cells = [];
    for (var i = 0; i < lead; i++)
        cells.push({ day: 0, today: false });
    for (var d = 1; d <= count; d++)
        cells.push({ day: d, today: !!isThisMonth && today.getDate() === d });
    while (cells.length % 7)
        cells.push({ day: 0, today: false });
    var weeks = [];
    for (var w = 0; w < cells.length; w += 7)
        weeks.push(cells.slice(w, w + 7));
    return weeks;
}

// The seven weekday headers from `firstDay`, named by `nameOf(day)` (day as
// in monthGrid: 0 = Sunday).
function weekdays(firstDay, nameOf) {
    var out = [];
    for (var i = 0; i < 7; i++)
        out.push(nameOf((firstDay + i) % 7));
    return out;
}
