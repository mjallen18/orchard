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

// ---- Editing a connection (the Details sheet) ----------------------------
// Read with `nmcli -t connection show uuid <uuid>` (no --show-secrets: no
// passwords are read), written with `nmcli connection modify`.

function settingsArgs(uuid) {
    return validUuid(uuid) ? ["nmcli", "-t", "connection", "show", "uuid", uuid] : [];
}

function deleteArgs(uuid) {
    return validUuid(uuid) ? ["nmcli", "connection", "delete", "uuid", uuid] : [];
}

// Apply saved changes to a connection that is up, without a full reconnect.
function reapplyArgs(device) {
    return /^[A-Za-z0-9_.:-]{1,15}$/.test(String(device || "")) ? ["nmcli", "device", "reapply", device] : [];
}

// `key:value` lines -> {key: value}; "--" (unset) becomes "".
function parseSettings(text) {
    var kv = {};
    String(text || "").split("\n").forEach(function (line) {
        var i = line.indexOf(":");
        if (i <= 0)
            return;
        var v = line.slice(i + 1).trim();
        kv[line.slice(0, i)] = v === "--" ? "" : v;
    });
    return kv;
}

function list(v) {
    return String(v || "").split(/[,\s]+/).filter(function (x) { return x !== ""; });
}

// The hardware setting group of a connection type, or "".
function hwKey(type) {
    return type === "802-11-wireless" ? "802-11-wireless" : type === "802-3-ethernet" ? "802-3-ethernet" : "";
}

var IPV4_MODES = [
    { value: "dhcp", label: "Using DHCP" },
    { value: "dhcp-manual", label: "Using DHCP with manual address" },
    { value: "manual", label: "Manually" },
    { value: "off", label: "Off" }
];
var IPV6_MODES = [
    { value: "auto", label: "Automatically" },
    { value: "link-local", label: "Link-local only" },
    { value: "off", label: "Off" }
];
// cloned-mac-address values; "" leaves it to NetworkManager's default.
var MAC_MODES = [
    { value: "", label: "Default" },
    { value: "permanent", label: "Hardware address" },
    { value: "stable", label: "Private (fixed)" },
    { value: "random", label: "Private (rotating)" }
];

// A mode list with the current value added when it is one the list doesn't
// offer (set elsewhere), so the pop-up still shows it.
function modesWith(modes, value, label) {
    for (var i = 0; i < modes.length; i++)
        if (modes[i].value === value)
            return modes;
    return modes.concat([{ value: value, label: label || value }]);
}

function labelFor(modes, value) {
    for (var i = 0; i < modes.length; i++)
        if (modes[i].value === value)
            return modes[i].label;
    return String(value || "");
}

// Settings -> the sheet's form. Strings throughout, as fields edit them.
function formFrom(kv) {
    var type = kv["connection.type"] || "";
    var hw = hwKey(type);
    var addrs = list(kv["ipv4.addresses"]);
    var a4 = addrs.length > 0 ? addrs[0].split("/") : ["", ""];
    var m4 = kv["ipv4.method"] || "auto";
    var ipv4Mode = m4 === "auto" ? (addrs.length > 0 ? "dhcp-manual" : "dhcp")
        : m4 === "manual" ? "manual"
        : m4 === "disabled" ? "off"
        : m4;
    var m6 = kv["ipv6.method"] || "auto";
    var ipv6Mode = m6 === "auto" || m6 === "dhcp" ? "auto"
        : m6 === "link-local" ? "link-local"
        : m6 === "disabled" || m6 === "ignore" ? "off"
        : m6;
    var mtu = hw ? String(kv[hw + ".mtu"] || "") : "";
    var cloned = hw ? String(kv[hw + ".cloned-mac-address"] || "") : "";
    return {
        uuid: kv["connection.uuid"] || "",
        id: kv["connection.id"] || "",
        type: type,
        hw: hw,
        autoconnect: kv["connection.autoconnect"] !== "no",
        ipv4Mode: ipv4Mode,
        ip: a4[0] || "",
        mask: a4[1] !== undefined && a4[1] !== "" ? prefixToMask(a4[1]) : "",
        router: kv["ipv4.gateway"] || "",
        ipv6Mode: ipv6Mode,
        dns: list(kv["ipv4.dns"]).concat(list(kv["ipv6.dns"])),
        search: list(kv["ipv4.dns-search"]),
        mtu: mtu === "auto" || mtu === "0" ? "" : mtu,
        mac: cloned
    };
}

function validIPv4(s) {
    var m = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(String(s || ""));
    if (!m)
        return false;
    for (var i = 1; i <= 4; i++)
        if (parseInt(m[i], 10) > 255 || (m[i].length > 1 && m[i].charAt(0) === "0"))
            return false;
    return true;
}

// Loose but safe: hex groups and colons, at most one "::".
function validIPv6(s) {
    var v = String(s || "");
    if (!/^[0-9A-Fa-f:]+$/.test(v) || v.indexOf(":") < 0 || v.split("::").length > 2)
        return false;
    var groups = v.split(":");
    if (groups.length > 8)
        return false;
    return groups.every(function (g) { return g.length <= 4; });
}

function validDns(s) {
    return validIPv4(s) || validIPv6(s);
}

function validDomain(s) {
    var v = String(s || "");
    return v.length > 0 && v.length <= 253
        && /^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\.?$/.test(v);
}

// "255.255.255.0", "/24" or "24" -> 24; -1 when not a contiguous mask.
function maskToPrefix(s) {
    var v = String(s || "").trim().replace(/^\//, "");
    if (/^\d{1,2}$/.test(v))
        return parseInt(v, 10) <= 32 ? parseInt(v, 10) : -1;
    if (!validIPv4(v))
        return -1;
    var bits = v.split(".").map(function (o) {
        var b = parseInt(o, 10).toString(2);
        return "00000000".slice(b.length) + b;
    }).join("");
    return /^1*0*$/.test(bits) ? bits.indexOf("0") < 0 ? 32 : bits.indexOf("0") : -1;
}

function validMac(s) {
    return /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(String(s || ""));
}

// "" = automatic; otherwise 576..9000.
function validMtu(s) {
    var v = String(s || "");
    if (v === "")
        return true;
    return /^\d+$/.test(v) && parseInt(v, 10) >= 576 && parseInt(v, 10) <= 9000;
}

// The first problem with a form, as {field, message}, or null.
function validate(f) {
    var addr = f.ipv4Mode === "manual" || f.ipv4Mode === "dhcp-manual";
    if (addr && !validIPv4(f.ip))
        return { field: "ip", message: "Enter an IPv4 address, such as 192.168.1.20." };
    if (addr && maskToPrefix(f.mask) < 0)
        return { field: "mask", message: "Enter a subnet mask, such as 255.255.255.0." };
    if (f.ipv4Mode === "manual" && f.router !== "" && !validIPv4(f.router))
        return { field: "router", message: "Enter the router's IPv4 address, or leave it empty." };
    for (var i = 0; i < f.dns.length; i++)
        if (!validDns(f.dns[i]))
            return { field: "dns", message: "“" + f.dns[i] + "” is not an IP address." };
    for (var j = 0; j < f.search.length; j++)
        if (!validDomain(f.search[j]))
            return { field: "search", message: "“" + f.search[j] + "” is not a domain name." };
    if (!validMtu(f.mtu))
        return { field: "mtu", message: "MTU is a number from 576 to 9000, or empty for automatic." };
    if (f.mac !== "" && MAC_MODES.every(function (m) { return m.value !== f.mac; }) && !validMac(f.mac))
        return { field: "mac", message: "Enter a MAC address, such as 02:00:00:00:00:01." };
    return null;
}

function sameList(a, b) {
    return a.length === b.length && a.every(function (x, i) { return x === b[i]; });
}

// `nmcli connection modify` for what changed between two forms, or [] when
// nothing did. Only modes the sheet offers are written; a mode set
// elsewhere (shared, manual IPv6 …) is left alone unless changed here.
function modifyArgs(before, after) {
    var kv = [];
    var ipv4Changed = before.ipv4Mode !== after.ipv4Mode || before.ip !== after.ip
        || before.mask !== after.mask || before.router !== after.router;
    if (ipv4Changed) {
        var addr = after.ip + "/" + maskToPrefix(after.mask);
        switch (after.ipv4Mode) {
        case "dhcp":
            kv.push("ipv4.method", "auto", "ipv4.addresses", "", "ipv4.gateway", "");
            break;
        case "dhcp-manual":
            kv.push("ipv4.method", "auto", "ipv4.addresses", addr, "ipv4.gateway", "");
            break;
        case "manual":
            kv.push("ipv4.method", "manual", "ipv4.addresses", addr, "ipv4.gateway", after.router);
            break;
        case "off":
            kv.push("ipv4.method", "disabled", "ipv4.addresses", "", "ipv4.gateway", "");
            break;
        }
    }
    if (before.ipv6Mode !== after.ipv6Mode) {
        var m6 = { auto: "auto", "link-local": "link-local", off: "disabled" }[after.ipv6Mode];
        if (m6)
            kv.push("ipv6.method", m6);
    }
    if (!sameList(before.dns, after.dns)) {
        kv.push("ipv4.dns", after.dns.filter(validIPv4).join(","));
        kv.push("ipv6.dns", after.dns.filter(function (d) { return !validIPv4(d); }).join(","));
    }
    if (!sameList(before.search, after.search))
        kv.push("ipv4.dns-search", after.search.join(","));
    if (after.hw && before.mtu !== after.mtu)
        kv.push(after.hw + ".mtu", after.mtu === "" ? "0" : after.mtu);
    if (after.hw && before.mac !== after.mac)
        kv.push(after.hw + ".cloned-mac-address", after.mac);
    if (before.autoconnect !== after.autoconnect)
        kv.push("connection.autoconnect", after.autoconnect ? "yes" : "no");
    if (kv.length === 0 || !validUuid(after.uuid))
        return [];
    return ["nmcli", "connection", "modify", "uuid", after.uuid].concat(kv);
}

// The Details sheet's sidebar for a row: [{id, label}].
function sections(row, editable) {
    var first = { id: "general", label: row && row.kind === "wifi" ? "Wi-Fi"
        : row && row.kind === "ethernet" ? "Ethernet"
        : row && row.kind === "vpn" ? "VPN" : "General" };
    if (!editable)
        return [first];
    var out = [first, { id: "tcpip", label: "TCP/IP" }, { id: "dns", label: "DNS" }];
    if (row && (row.kind === "wifi" || row.kind === "ethernet"))
        out.push({ id: "hardware", label: "Hardware" });
    return out;
}

// Importing a VPN configuration file: WireGuard .conf or OpenVPN .ovpn.
function importType(path) {
    var p = String(path || "");
    return /\.conf$/i.test(p) ? "wireguard" : /\.ovpn$/i.test(p) ? "openvpn" : "";
}

function importArgs(path) {
    var p = String(path || "");
    var t = importType(p);
    if (!t || p.charAt(0) !== "/" || /[\n\r]/.test(p))
        return [];
    return ["nmcli", "connection", "import", "type", t, "file", p];
}

// A connection a row can edit: its own (VPN rows), the active one by name,
// or for an idle Ethernet device the first saved wired connection.
function editableUuid(row, connections) {
    if (!row)
        return "";
    if (row.uuid)
        return row.uuid;
    var cs = connections || [];
    var byName = cs.filter(function (c) { return row.connection && c.name === row.connection; })[0];
    if (byName)
        return byName.uuid;
    if (row.kind === "ethernet") {
        var wired = cs.filter(function (c) { return c.type === "802-3-ethernet"; })[0];
        return wired ? wired.uuid : "";
    }
    return "";
}
