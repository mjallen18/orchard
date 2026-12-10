.pragma library

// System Settings window: pure helpers for its Wi-Fi and Bluetooth panes.
// Network ordering is shared with the Control Centre (ccmodel.js).

var DASH = "—";
var PANES = ["wifi", "bluetooth"];

// Pane to show for an IPC/menu request; unknown or empty -> Wi-Fi.
function pane(name) {
    var n = String(name || "").toLowerCase();
    return PANES.indexOf(n) >= 0 ? n : "wifi";
}

function paneTitle(name) {
    return pane(name) === "bluetooth" ? "Bluetooth" : "Wi-Fi";
}

// `nmcli -t -f IP4.ADDRESS,IP4.GATEWAY device show <iface>` ->
// {ip, router}; the prefix length is dropped, a missing value is DASH.
function parseDeviceShow(text) {
    var ip = "";
    var router = "";
    String(text || "").split("\n").forEach(function (line) {
        var i = line.indexOf(":");
        if (i < 0)
            return;
        var key = line.slice(0, i);
        var val = line.slice(i + 1).trim();
        if (!ip && /^IP4\.ADDRESS(\[\d+\])?$/.test(key))
            ip = val.split("/")[0];
        else if (!router && key === "IP4.GATEWAY" && val !== "" && val !== "--")
            router = val;
    });
    return { ip: ip || DASH, router: router || DASH };
}

// `nmcli -t -f connection.autoconnect connection show id <name>` -> true,
// false, or null when unreadable.
function parseAutoconnect(text) {
    var m = /connection\.autoconnect:(yes|no)/.exec(String(text || ""));
    return m ? m[1] === "yes" : null;
}

// argv (no shell) for nmcli calls; [] when the name is unusable.
function detailsArgs(iface) {
    return iface ? ["nmcli", "-t", "-f", "IP4.ADDRESS,IP4.GATEWAY", "device", "show", String(iface)] : [];
}

function autoconnectReadArgs(name) {
    return name ? ["nmcli", "-t", "-f", "connection.autoconnect", "connection", "show", "id", String(name)] : [];
}

function autoconnectSetArgs(name, on) {
    return name ? ["nmcli", "connection", "modify", "id", String(name), "connection.autoconnect", on ? "yes" : "no"] : [];
}

// Join a network that is not broadcast ("Other…"). The password goes to
// nmcli's --ask prompt on stdin, never on the command line.
function hiddenJoinArgs(ssid) {
    var s = String(ssid || "").trim();
    return s ? ["nmcli", "--ask", "device", "wifi", "connect", s, "hidden", "yes"] : [];
}

// Bluetooth. devs: [{name, address, paired, connected, pairing, state,
// battery (0..1, or <0 when unknown), icon}]. My Devices are the paired ones,
// connected first, then by name; Nearby Devices are unpaired ones with a
// name (macOS hides bare addresses), by name.
function btSections(devs) {
    var mine = [];
    var nearby = [];
    (devs || []).forEach(function (d) {
        if (d.paired)
            mine.push(d);
        else if (d.name && d.name !== d.address && !/^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$/i.test(d.name))
            nearby.push(d);
    });
    var byName = function (a, b) {
        return String(a.name).localeCompare(String(b.name));
    };
    mine.sort(function (a, b) {
        return (b.connected ? 1 : 0) - (a.connected ? 1 : 0) || byName(a, b);
    });
    nearby.sort(byName);
    return { mine: mine, nearby: nearby };
}

// Status line under a device name.
function btStatus(d) {
    if (!d)
        return "";
    if (d.pairing)
        return "Pairing…";
    if (d.state === "connecting")
        return "Connecting…";
    if (d.state === "disconnecting")
        return "Disconnecting…";
    if (d.connected)
        return "Connected";
    return d.paired ? "Not Connected" : "";
}

// 0.8 -> "80%"; unknown -> "".
function batteryLabel(b) {
    if (typeof b !== "number" || b < 0 || isNaN(b))
        return "";
    return Math.round(Math.min(1, b) * 100) + "%";
}

// Shell icon slot for a BlueZ device icon name, or "" to look the name up in
// the icon theme instead.
function deviceSlot(icon) {
    var i = String(icon || "");
    if (/headset/.test(i))
        return "output-headset";
    if (/headphone|audio-card/.test(i))
        return "output-headphones";
    if (/speaker/.test(i))
        return "output-speakers";
    if (i === "")
        return "bluetooth-on";
    return "";
}
