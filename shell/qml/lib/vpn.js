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

// Shared VPN service (services/Vpn.qml): one `systemctl show` for every
// network per poll, and one `ip addr` for every address.

function statusArgsAll(names) {
    var units = (names || []).map(unit).filter(function (u) { return u !== ""; });
    return units.length === 0 ? [] : ["systemctl", "show"].concat(units,
        ["-p", "Id", "-p", "ActiveState", "-p", "SubState", "-p", "ActiveEnterTimestamp"]);
}

// `systemctl show u1 u2 -p Id -p …` (blocks split by a blank line) ->
// {<network name>: {state, since}}; blocks without a nebula@ Id are ignored.
function parseShowAll(text) {
    var out = {};
    String(text || "").split(/\n\s*\n/).forEach(function (block) {
        var m = /^Id=nebula@(.+)\.service\s*$/m.exec(block);
        if (m && validName(m[1]))
            out[m[1]] = parseShow(block);
    });
    return out;
}

function addrAllArgs() {
    return ["ip", "-j", "-4", "addr", "show"];
}

// `ip -j -4 addr show` (every device) -> first IPv4 of `device`, or "".
function addrFor(json, device) {
    var list = null;
    try {
        list = JSON.parse(json);
    } catch (e) {
        list = null;
    }
    if (!Array.isArray(list) || !device)
        return "";
    for (var i = 0; i < list.length; i++)
        if (list[i] && list[i].ifname === device)
            return parseAddr(JSON.stringify([list[i]]));
    return "";
}

// The state a view shows: the switch's wish while systemctl runs ("start" /
// "stop"), else the polled state.
function shownState(polled, pending) {
    if (pending === "start")
        return "connecting";
    if (pending === "stop")
        return "disconnecting";
    return polled || "disconnected";
}

// Whether a network's switch reads as on.
function isOn(state) {
    return state === "connected" || state === "connecting";
}

// Names of the connected networks, in `names` order.
function connected(names, states) {
    return (names || []).filter(function (n) {
        return states && states[n] && states[n].state === "connected";
    });
}

// Control Centre tile subtitle: macOS's "Connected" / "Not Connected".
function tileSubtitle(state) {
    switch (state) {
    case "connected":
        return "Connected";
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

// A line of `ip -o monitor link` -> whether it is about one of `devices`
// (a nebula tun device appearing or going away). With a network whose
// device is unknown (""), every link event counts.
function linkEvent(line, devices) {
    var devs = devices || [];
    if (devs.length === 0)
        return false;
    var m = /^(?:Deleted )?\d+: ([^:@\s]+)[:@]/.exec(String(line || ""));
    for (var i = 0; i < devs.length; i++) {
        if (!devs[i])
            return true;
        if (m && m[1] === devs[i])
            return true;
    }
    return false;
}
