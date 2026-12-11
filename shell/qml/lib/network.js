.pragma library

// System Settings > Network: NetworkManager devices and connections, read
// with `nmcli -t`, as macOS's list of network services (Wi-Fi, Ethernet,
// VPNs …) with a status dot and a Details sheet. Pure helpers.

var DASH = "—";

// Every device with its addresses, in one call (blocks split by a blank line).
// `device show` prints one "KEY:value" per line and does not escape colons.
function deviceArgs() {
    return ["nmcli", "-t", "-f",
        "GENERAL.DEVICE,GENERAL.TYPE,GENERAL.STATE,GENERAL.CONNECTION,GENERAL.HWADDR,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,IP6.ADDRESS,IP6.GATEWAY",
        "device", "show"];
}

// Saved connections; terse multi-field output escapes ':' and '\' with '\'.
function connectionArgs() {
    return ["nmcli", "-t", "-f", "NAME,UUID,TYPE,DEVICE,ACTIVE", "connection", "show"];
}

function validUuid(u) {
    return typeof u === "string" && /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(u);
}

// Bring a VPN connection up or down. NetworkManager asks its secret agent
// (nm-applet) for anything it needs.
function toggleArgs(uuid, on) {
    return validUuid(uuid) ? ["nmcli", "connection", on ? "up" : "down", "uuid", uuid] : [];
}

function advancedArgs() {
    return ["nm-connection-editor"];
}

// One terse line -> fields, honouring nmcli's '\:' and '\\' escapes.
function splitTerse(line) {
    var out = [];
    var cur = "";
    var s = String(line || "");
    for (var i = 0; i < s.length; i++) {
        var c = s.charAt(i);
        if (c === "\\" && i + 1 < s.length) {
            cur += s.charAt(++i);
        } else if (c === ":") {
            out.push(cur);
            cur = "";
        } else {
            cur += c;
        }
    }
    out.push(cur);
    return out;
}

// `nmcli -t … device show` -> [{device, type, state (NM code), connection,
// hwaddr, ip4: ["a.b.c.d/24"], gateway, dns: [], ip6: [], gateway6}].
function parseDevices(text) {
    var out = [];
    String(text || "").split(/\n\s*\n/).forEach(function (block) {
        var d = { device: "", type: "", state: 0, connection: "", hwaddr: "", ip4: [], gateway: "", dns: [], ip6: [], gateway6: "" };
        block.split("\n").forEach(function (line) {
            var i = line.indexOf(":");
            if (i <= 0)
                return;
            var key = line.slice(0, i).replace(/\[\d+\]$/, "");
            var val = line.slice(i + 1).trim();
            if (val === "" || val === "--")
                return;
            switch (key) {
            case "GENERAL.DEVICE":
                d.device = val;
                break;
            case "GENERAL.TYPE":
                d.type = val;
                break;
            case "GENERAL.STATE":
                d.state = parseInt(val, 10) || 0;
                break;
            case "GENERAL.CONNECTION":
                d.connection = val;
                break;
            case "GENERAL.HWADDR":
                d.hwaddr = val;
                break;
            case "IP4.ADDRESS":
                d.ip4.push(val);
                break;
            case "IP4.GATEWAY":
                d.gateway = val;
                break;
            case "IP4.DNS":
                d.dns.push(val);
                break;
            case "IP6.ADDRESS":
                d.ip6.push(val);
                break;
            case "IP6.GATEWAY":
                d.gateway6 = val;
                break;
            }
        });
        if (d.device)
            out.push(d);
    });
    return out;
}

// `nmcli -t -f NAME,UUID,TYPE,DEVICE,ACTIVE connection show` ->
// [{name, uuid, type, device, active}].
function parseConnections(text) {
    var out = [];
    String(text || "").split("\n").forEach(function (line) {
        if (line.trim() === "")
            return;
        var f = splitTerse(line);
        if (f.length < 5 || !f[0])
            return;
        out.push({ name: f[0], uuid: f[1], type: f[2], device: f[3], active: f[4] === "yes" });
    });
    return out;
}

function isVpnType(t) {
    return t === "vpn" || t === "wireguard";
}

// NM device type -> row kind; "" = not listed. Loopback, Wi-Fi P2P, bridges
// and veth pairs are plumbing, not services a person picks.
function kindOf(type) {
    switch (type) {
    case "wifi":
        return "wifi";
    case "ethernet":
        return "ethernet";
    case "wireguard":
    case "tun":
        return "vpn";
    case "gsm":
    case "cdma":
        return "cellular";
    case "bt":
        return "bluetooth";
    default:
        return "";
    }
}

var KIND_ORDER = ["wifi", "ethernet", "vpn", "cellular", "bluetooth"];

// NM device state codes (NMDeviceState).
function statusFor(kind, state) {
    if (state === 100)
        return { label: "Connected", dot: "green" };
    if (state >= 40 && state < 100)
        return { label: "Connecting…", dot: "yellow" };
    if (state === 110)
        return { label: "Disconnecting…", dot: "yellow" };
    if (state === 120)
        return { label: "Failed", dot: "red" };
    if (state === 20)
        return kind === "ethernet" ? { label: "Cable Unplugged", dot: "red" }
            : kind === "wifi" ? { label: "Off", dot: "grey" }
            : { label: "Unavailable", dot: "grey" };
    if (state === 10)
        return { label: "Not Managed", dot: "grey" };
    return { label: "Not Connected", dot: kind === "vpn" ? "grey" : "red" };
}

// The service list. devices/connections from the parsers; `hidden` is a
// list of device names shown elsewhere (the Nebula tun devices, which have
// their own VPN pane). Rows: {id, kind, label, device, connection, uuid
// (VPN connections, so they can be toggled), status, dot, connected, dev
// (the parsed device, for Details; null for an inactive VPN)}.
// Connected services first, then by kind and label, as macOS orders them.
function services(devices, connections, hidden) {
    var hide = hidden || [];
    var conns = connections || [];
    var rows = [];
    var ethernets = (devices || []).filter(function (d) { return d.type === "ethernet"; }).length;
    var vpnByName = {};
    conns.forEach(function (c) {
        if (isVpnType(c.type))
            vpnByName[c.name] = c;
    });
    var claimed = {};

    (devices || []).forEach(function (d) {
        var kind = kindOf(d.type);
        if (!kind || hide.indexOf(d.device) >= 0)
            return;
        // Bluetooth PAN and tun devices only while in use.
        if ((kind === "bluetooth" || d.type === "tun") && d.state !== 100)
            return;
        var c = d.connection && vpnByName[d.connection] ? vpnByName[d.connection] : null;
        if (c)
            claimed[c.uuid] = true;
        var label = kind === "wifi" ? "Wi-Fi"
            : kind === "ethernet" ? (ethernets > 1 ? "Ethernet (" + d.device + ")" : "Ethernet")
            : kind === "cellular" ? "Cellular"
            : kind === "bluetooth" ? "Bluetooth PAN"
            : (d.connection || d.device);
        var st = statusFor(kind, d.state);
        rows.push({
            id: "dev:" + d.device,
            kind: kind,
            label: label,
            device: d.device,
            connection: d.connection,
            uuid: c ? c.uuid : "",
            status: st.label,
            dot: st.dot,
            connected: d.state === 100,
            dev: d
        });
    });

    // VPN connections without their own device (inactive ones, and
    // plugin VPNs, which NetworkManager lists on the device they ride on).
    conns.forEach(function (c) {
        if (!isVpnType(c.type) || claimed[c.uuid])
            return;
        var dev = null;
        if (c.active && c.type === "vpn")
            dev = (devices || []).filter(function (d) { return d.connection === c.name; })[0] || null;
        rows.push({
            id: "con:" + c.uuid,
            kind: "vpn",
            label: c.name,
            device: dev ? dev.device : "",
            connection: c.name,
            uuid: c.uuid,
            status: c.active ? "Connected" : "Not Connected",
            dot: c.active ? "green" : "grey",
            connected: c.active,
            dev: dev
        });
    });

    rows.sort(function (a, b) {
        return (b.connected ? 1 : 0) - (a.connected ? 1 : 0)
            || KIND_ORDER.indexOf(a.kind) - KIND_ORDER.indexOf(b.kind)
            || String(a.label).localeCompare(String(b.label));
    });
    return rows;
}

// 24 -> "255.255.255.0".
function prefixToMask(prefix) {
    var p = parseInt(prefix, 10);
    if (!(p >= 0 && p <= 32))
        return "";
    var parts = [];
    for (var i = 0; i < 4; i++) {
        var bits = Math.max(0, Math.min(8, p - i * 8));
        parts.push(256 - Math.pow(2, 8 - bits));
    }
    return parts.join(".");
}

// The Details sheet's rows for a parsed device: [{label, value}]. Link-local
// IPv6 addresses are left out when a routable one exists.
function detailRows(dev) {
    if (!dev)
        return [];
    var rows = [];
    var a4 = dev.ip4.length > 0 ? dev.ip4[0].split("/") : null;
    rows.push({ label: "IP address", value: a4 ? a4[0] : DASH });
    rows.push({ label: "Subnet mask", value: a4 && a4[1] !== undefined ? prefixToMask(a4[1]) || DASH : DASH });
    rows.push({ label: "Router", value: dev.gateway || DASH });
    rows.push({ label: "DNS servers", value: dev.dns.length > 0 ? dev.dns.join(", ") : DASH });
    var six = dev.ip6.map(function (a) { return a.split("/")[0]; });
    var global = six.filter(function (a) { return !/^fe80:/i.test(a); });
    var shown = global.length > 0 ? global : six;
    rows.push({ label: "IPv6 address", value: shown.length > 0 ? shown[0] : DASH });
    if (dev.hwaddr && !/^(00:){5}00$/.test(dev.hwaddr))
        rows.push({ label: "Hardware address", value: dev.hwaddr });
    rows.push({ label: "Interface", value: dev.device || DASH });
    return rows;
}

// Status dot colours (macOS's green / yellow / red / grey).
function dotColor(dot) {
    return ({ green: "#32d74b", yellow: "#ffd60a", red: "#ff453a" })[dot] || "#8e8e93";
}

// Sidebar/row tile for a kind: {glyph, tint}.
function tileFor(kind) {
    switch (kind) {
    case "wifi":
        return { glyph: "wifi-3", tint: "#0a84ff" };
    case "ethernet":
        return { glyph: "ethernet", tint: "#0a84ff" };
    case "vpn":
        return { glyph: "vpn", tint: "#0a84ff" };
    case "bluetooth":
        return { glyph: "bluetooth-on", tint: "#0a84ff" };
    default:
        return { glyph: "network", tint: "#8e8e93" };
    }
}
