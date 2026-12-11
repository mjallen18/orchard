.pragma library

// Nebula VPN networks (services.nebula.networks): each runs as the system
// unit nebula@<name>.service on its own tun device. Pure helpers for the
// System Settings VPN pane.

var DASH = "—";

// Network names become unit names: only what NixOS attribute names that
// make sense as units allow. Anything else is refused (no argv built).
function validName(name) {
    return typeof name === "string" && /^[A-Za-z0-9_.-]+$/.test(name) && name !== "." && name !== "..";
}

function unit(name) {
    return validName(name) ? "nebula@" + name + ".service" : "";
}

function statusArgs(name) {
    var u = unit(name);
    return u ? ["systemctl", "show", u, "-p", "ActiveState", "-p", "SubState", "-p", "ActiveEnterTimestamp"] : [];
}

// `systemctl start|stop`; the module's polkit rule lets the session user do
// this without a password (programs.orchard.vpn.nebula.withoutPassword).
function toggleArgs(name, on) {
    var u = unit(name);
    return u ? ["systemctl", on ? "start" : "stop", u] : [];
}

function addrArgs(device) {
    return validName(device) ? ["ip", "-j", "-4", "addr", "show", "dev", device] : [];
}

// `systemctl show -p …` -> {state: "connected"|"connecting"|"disconnecting"|
// "disconnected"|"failed", since: "<ActiveEnterTimestamp>"}.
function parseShow(text) {
    var kv = {};
    String(text || "").split("\n").forEach(function (line) {
        var i = line.indexOf("=");
        if (i > 0)
            kv[line.slice(0, i)] = line.slice(i + 1).trim();
    });
    var a = kv.ActiveState || "";
    var state = a === "active" ? "connected"
        : a === "activating" || a === "reloading" ? "connecting"
        : a === "deactivating" ? "disconnecting"
        : a === "failed" ? "failed"
        : "disconnected";
    return { state: state, since: state === "connected" ? (kv.ActiveEnterTimestamp || "") : "" };
}

// `ip -j -4 addr show dev X` -> "10.1.1.8/24" (first IPv4), or "".
function parseAddr(json) {
    var list = null;
    try {
        list = JSON.parse(json);
    } catch (e) {
        list = null;
    }
    if (!Array.isArray(list) || list.length === 0)
        return "";
    var infos = list[0].addr_info || [];
    for (var i = 0; i < infos.length; i++)
        if (infos[i].family === "inet" && infos[i].local)
            return infos[i].local + (infos[i].prefixlen !== undefined ? "/" + infos[i].prefixlen : "");
    return "";
}

// "Thu 2026-12-10 16:15:06 CST" -> "16:15" when `today` ("2026-12-10") is
// that day, else "2026-12-10 16:15"; DASH when unreadable.
function since(ts, today) {
    var m = /(\d{4}-\d{2}-\d{2}) (\d{2}):(\d{2})/.exec(String(ts || ""));
    if (!m)
        return DASH;
    var hm = m[2] + ":" + m[3];
    return m[1] === today ? hm : m[1] + " " + hm;
}

function statusLabel(state, addr) {
    switch (state) {
    case "connected":
        return addr ? "Connected · " + addr.split("/")[0] : "Connected";
    case "connecting":
        return "Connecting…";
    case "disconnecting":
        return "Disconnecting…";
    case "failed":
        return "Couldn't connect";
    default:
        return "Not Connected";
    }
}
