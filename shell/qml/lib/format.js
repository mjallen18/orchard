.pragma library

var DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

// macOS default menu-bar clock, en_US: "Mon Dec 7  2:05 PM" (two spaces
// before the time). Hand-rolled so it never depends on the process locale.
// `opts` (all optional): hour24 ("14:05"), weekday and date (default true,
// each can be left out), seconds ("2:05:09 PM").
function clockString(date, opts) {
    var o = opts || {};
    var h = date.getHours();
    var m = date.getMinutes();
    var two = function (n) { return (n < 10 ? "0" : "") + n; };
    var time;
    if (o.hour24)
        time = two(h) + ":" + two(m);
    else
        time = (h % 12 === 0 ? 12 : h % 12) + ":" + two(m);
    if (o.seconds)
        time += ":" + two(date.getSeconds());
    if (!o.hour24)
        time += " " + (h < 12 ? "AM" : "PM");
    var day = [];
    if (o.weekday !== false)
        day.push(DAYS[date.getDay()]);
    if (o.date !== false)
        day.push(MONTHS[date.getMonth()] + " " + date.getDate());
    return day.length > 0 ? day.join(" ") + "  " + time : time;
}
