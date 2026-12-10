.pragma library

var DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

// macOS default menu-bar clock, en_US: "Mon Dec 7  2:05 PM" (two spaces
// before the time). Hand-rolled so it never depends on the process locale.
function clockString(date) {
    var h = date.getHours();
    var m = date.getMinutes();
    var h12 = h % 12 === 0 ? 12 : h % 12;
    return DAYS[date.getDay()] + " " + MONTHS[date.getMonth()] + " " + date.getDate()
        + "  " + h12 + ":" + (m < 10 ? "0" : "") + m + " " + (h < 12 ? "AM" : "PM");
}
