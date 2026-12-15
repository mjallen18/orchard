.pragma library

// System Settings window: pure helpers for its panes. Network ordering is
// shared with the Control Centre (ccmodel.js).

var DASH = "—";

// The sidebar, in macOS 27's grouping. `glyph` is an icon slot (../icons);
// `keywords` are what Spotlight also finds the pane by (lib/spotlight.js).
var SIDEBAR = [
    [
        { id: "wifi", label: "Wi-Fi", glyph: "wifi-3", tint: "#0a84ff",
          keywords: ["wifi", "wireless", "internet"] },
        { id: "bluetooth", label: "Bluetooth", glyph: "bluetooth-on", tint: "#0a84ff",
          keywords: ["headphones", "pair", "devices", "wireless"] },
        { id: "network", label: "Network", glyph: "network", tint: "#0a84ff",
          keywords: ["ethernet", "internet", "ip address"] },
        { id: "vpn", label: "VPN", glyph: "lock", tint: "#0a84ff",
          keywords: ["tunnel", "remote"] }
    ],
    [
        { id: "battery", label: "Battery", glyph: "battery-full", tint: "#30d158",
          keywords: ["power", "energy saver", "low power mode", "sleep", "charge"] }
    ],
    [
        { id: "general", label: "General", glyph: "gear", tint: "#8e8e93",
          keywords: ["about this mac", "software update", "update", "storage", "disk", "memory", "computer name", "version"] },
        { id: "datetime", label: "Date & Time", glyph: "clock", tint: "#0a84ff",
          keywords: ["clock", "time zone", "timezone", "24-hour", "date"] },
        { id: "language", label: "Language & Region", glyph: "globe", tint: "#0a84ff",
          keywords: ["region", "locale", "first day of the week"] },
        { id: "appearance", label: "Appearance", glyph: "appearance", tint: "#1c1c1e",
          keywords: ["dark mode", "light mode", "accent colour", "accent color", "theme", "fonts", "text size", "pointer", "cursor"] },
        { id: "desktop", label: "Desktop & Dock", glyph: "dock", tint: "#636366",
          keywords: ["wallpaper", "background", "hot corners", "magnification"] },
        { id: "displays", label: "Displays", glyph: "sun", tint: "#0a84ff",
          keywords: ["brightness", "resolution", "refresh rate", "night shift", "monitor", "screen"] }
    ],
    [
        { id: "keyboard", label: "Keyboard", glyph: "keyboard", tint: "#8e8e93",
          keywords: ["key repeat", "typing", "layout", "input sources"] },
        { id: "trackpad", label: "Trackpad", glyph: "trackpad", tint: "#8e8e93",
          keywords: ["mouse", "scrolling", "natural scrolling", "tap to click", "tracking speed"] },
        { id: "printers", label: "Printers", glyph: "printer", tint: "#8e8e93",
          keywords: ["printer", "print", "printing"] }
    ],
    [
        { id: "notifications", label: "Notifications", glyph: "bell", tint: "#ff3b30",
          keywords: ["do not disturb", "banners", "alerts"] },
        { id: "sound", label: "Sound", glyph: "speaker-3", tint: "#ff375f",
          keywords: ["volume", "audio", "speakers", "output", "input", "microphone", "mute"] },
        { id: "privacy", label: "Privacy & Security", glyph: "shield", tint: "#0a84ff",
          keywords: ["security", "firewall", "camera", "microphone", "screen recording", "clipboard", "fingerprint", "encryption", "filevault", "lock screen"] }
    ]
];

function paneIds() {
    var out = [];
    SIDEBAR.forEach(function (g) {
        g.forEach(function (i) { out.push(i.id); });
    });
    return out;
}

// Pane to show for an IPC/menu request ("wi-fi" and "wifi" both work);
// unknown or empty keeps `current`, else General.
function pane(name, current) {
    var n = String(name || "").toLowerCase().replace(/[^a-z]/g, "");
    if (n === "dock")
        n = "desktop";
    else if (n === "dateandtime" || n === "time")
        n = "datetime";
    else if (n === "privacysecurity" || n === "security")
        n = "privacy";
    else if (n === "languageregion" || n === "languageandregion" || n === "region")
        n = "language";
    var ids = paneIds();
    if (ids.indexOf(n) >= 0)
        return n;
    return ids.indexOf(current) >= 0 ? current : "general";
}

function paneItem(name) {
    var id = pane(name);
    var found = null;
    SIDEBAR.forEach(function (g) {
        g.forEach(function (i) {
            if (i.id === id)
                found = i;
        });
    });
    return found;
}

function paneTitle(name) {
    return paneItem(name).label;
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

// General > About and Storage.

// `df -B1 --output=size,avail <path>` -> {size, avail} in bytes, or null.
function parseDf(text) {
    var lines = String(text || "").trim().split("\n");
    if (lines.length < 2)
        return null;
    var f = lines[lines.length - 1].trim().split(/\s+/);
    var size = parseInt(f[0], 10);
    var avail = parseInt(f[1], 10);
    if (!(size > 0) || isNaN(avail))
        return null;
    return { size: size, avail: avail };
}

// Decimal units, as macOS shows storage: 334948851712 -> "335 GB".
function formatBytes(n) {
    if (!(n >= 0))
        return DASH;
    var units = ["bytes", "KB", "MB", "GB", "TB"];
    var i = 0;
    while (n >= 1000 && i < units.length - 1) {
        n /= 1000;
        i++;
    }
    var v = n >= 100 || i === 0 ? Math.round(n) : Math.round(n * 10) / 10;
    return v + " " + units[i];
}

// "215.8 GB available of 335 GB".
function storageLabel(df) {
    if (!df)
        return DASH;
    return formatBytes(df.avail) + " available of " + formatBytes(df.size);
}

// `nixos-version --json` -> {version: "27.05", build: "2026-12-03",
// nixpkgs: "106a27cc58e9"}; missing parts are DASH.
function parseNixosVersion(text) {
    var d = null;
    try {
        d = JSON.parse(text);
    } catch (e) {
        d = null;
    }
    var v = d && typeof d.nixosVersion === "string" ? d.nixosVersion : "";
    var m = /^(\d+\.\d+)(?:\.(\d{4})(\d{2})(\d{2}))?/.exec(v);
    var rev = d && typeof d.nixpkgsRevision === "string" ? d.nixpkgsRevision : "";
    var conf = d && typeof d.configurationRevision === "string" ? d.configurationRevision : "";
    return {
        version: m ? m[1] : DASH,
        build: m && m[2] ? m[2] + "-" + m[3] + "-" + m[4] : DASH,
        nixpkgs: rev ? rev.slice(0, 12) : DASH,
        configuration: conf ? conf.slice(0, 12) : DASH
    };
}

// Battery.

// Seconds -> "3:05"; nothing for 0 or unknown.
function duration(seconds) {
    if (!(seconds > 0))
        return "";
    var m = Math.round(seconds / 60);
    var h = Math.floor(m / 60);
    m = m % 60;
    return h + ":" + (m < 10 ? "0" : "") + m;
}

// The line under the charge level. state: "charging", "discharging", "full"
// or "pending"; times in seconds.
function batteryStatus(state, onBattery, toEmpty, toFull) {
    if (state === "full")
        return "Fully Charged";
    if (state === "charging") {
        var t = duration(toFull);
        return t ? "Charging, " + t + " until full" : "Charging";
    }
    if (!onBattery)
        return "Not Charging";
    var e = duration(toEmpty);
    return e ? e + " remaining" : "On Battery";
}

// Health percentage (UPower) -> macOS's word for it.
function batteryHealth(percent) {
    if (!(percent > 0))
        return DASH;
    return percent >= 80 ? "Normal" : "Service Recommended";
}

// Displays.

// `hyprctl monitors -j` -> [{name, label, resolution, looksLike, refresh,
// scale}] (resolution in pixels; looksLike is the logical size).
function displayRows(json) {
    var list = null;
    try {
        list = JSON.parse(json);
    } catch (e) {
        list = null;
    }
    if (!Array.isArray(list))
        return [];
    return list.map(function (m) {
        var scale = m.scale > 0 ? m.scale : 1;
        var desc = String(m.description || "");
        var builtIn = /^eDP/.test(m.name || "");
        return {
            name: String(m.name || ""),
            label: builtIn ? "Built-in Display" : (desc.replace(/\s+\S*[0-9a-f]{8}$/i, "") || String(m.name || "")),
            resolution: m.width + " \u00d7 " + m.height,
            looksLike: Math.round(m.width / scale) + " \u00d7 " + Math.round(m.height / scale),
            refresh: Math.round(m.refreshRate || 0) + " Hz",
            scale: scale
        };
    });
}

// Sound.

// Volume 0..1 -> slider value; mute shows as 0 on the slider like macOS.
function sliderVolume(volume, muted) {
    if (muted || !(volume > 0))
        return 0;
    return Math.min(1, volume);
}

// Pipewire nodes (plain objects: id, name, description, nickname) -> rows
// {id, label, type}; `kind` is "output" or "input".
function deviceRows(nodes, defaultId, kind) {
    var out = (nodes || []).map(function (n) {
        var label = String(n.description || n.nickname || n.name || "");
        var name = String(n.name || "").toLowerCase();
        var type = /bluez/.test(name) ? "Bluetooth"
            : /hdmi|displayport/.test(name + " " + label.toLowerCase()) ? "HDMI"
            : /usb/.test(name) ? "USB"
            : "Built-in";
        return { id: n.id, label: label, type: type, selected: n.id === defaultId };
    });
    out.sort(function (a, b) { return a.label < b.label ? -1 : a.label > b.label ? 1 : 0; });
    return out;
}

// "16-inch, M2 Pro, 2023" -> "Apple M2 Pro"; DASH when no Apple chip is named.
function chipFromDetail(detail) {
    var m = /\b(M\d+(?: (?:Pro|Max|Ultra))?)\b/.exec(String(detail || ""));
    return m ? "Apple " + m[1] : DASH;
}
