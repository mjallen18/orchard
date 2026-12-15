.pragma library

// CUPS printers for System Settings > Printers: argv builders and parsers
// for lpstat / lpinfo / lpadmin and friends. Pure; services/Printers.qml
// runs the commands.

var DASH = "—";

// CUPS queue names: letters, digits, "_" and "-" (the pane suggests names
// in this shape). Anything else is refused, so no argv is built from it.
function validName(name) {
    return typeof name === "string" && /^[A-Za-z0-9_-]+$/.test(name) && name.length <= 127;
}

// A job id is "<queue>-<number>".
function validJob(id) {
    return typeof id === "string" && /^[A-Za-z0-9_-]+-[0-9]+$/.test(id);
}

// Device URIs the Add sheet may use: driverless (IPP Everywhere) ones.
function validUri(uri) {
    return typeof uri === "string" && /^(dnssd|ipp|ipps|usb):\/\/[^\s]+$/.test(uri);
}

function statusArgs() {
    return ["lpstat", "-p", "-d", "-v"];
}

function jobsArgs() {
    return ["lpstat", "-o"];
}

// The per-user default (~/.cups/lpoptions): needs no administrator.
function defaultArgs(name) {
    return validName(name) ? ["lpoptions", "-d", name] : [];
}

function cancelArgs(job) {
    return validJob(job) ? ["cancel", job] : [];
}

// Pause / resume a queue (needs a CUPS administrator).
function enableArgs(name, on) {
    return validName(name) ? [on ? "cupsenable" : "cupsdisable", name] : [];
}

function removeArgs(name) {
    return validName(name) ? ["lpadmin", "-x", name] : [];
}

// A small text page to the queue, so there is something to look at.
function testPageArgs(name) {
    if (!validName(name))
        return [];
    var page = "Orchard test page\n\nIf you can read this, the printer works.\n"
        + "Printer: " + name + "\n";
    return ["sh", "-c", "printf '%s' \"$1\" | lp -d \"$2\" -t 'Test page'", "sh", page, name];
}

function scanArgs() {
    return ["lpinfo", "--include-schemes", "usb,dnssd,ipp,ipps", "-v"];
}

// Driverless (IPP Everywhere) setup, enabled and accepting jobs.
function addArgs(name, uri) {
    if (!validName(name) || !validUri(uri))
        return [];
    return ["lpadmin", "-p", name, "-E", "-v", uri, "-m", "everywhere"];
}

// `lpstat -p -d -v` -> {printers: [{name, state, reason, device}], default}.
// state: "idle" | "printing" | "paused". A paused queue's reason is the
// indented line after it ("Paused", "Unplugged or turned off", …).
function parseStatus(text) {
    var printers = [];
    var byName = {};
    var def = "";
    var cur = null;
    String(text || "").split("\n").forEach(function (line) {
        var m;
        if ((m = /^printer (\S+) (.*)$/.exec(line))) {
            var rest = m[2];
            var state = /^now printing/.test(rest) ? "printing"
                : /^disabled/.test(rest) ? "paused"
                : "idle";
            cur = { name: m[1], state: state, reason: "", device: "" };
            printers.push(cur);
            byName[cur.name] = cur;
        } else if ((m = /^system default destination: (\S+)/.exec(line))) {
            def = m[1];
            cur = null;
        } else if ((m = /^device for (\S+?): (.+)$/.exec(line))) {
            if (byName[m[1]])
                byName[m[1]].device = m[2].trim();
            cur = null;
        } else if (cur && /^\s+\S/.test(line)) {
            cur.reason = line.trim();
        } else {
            cur = null;
        }
    });
    return { printers: printers, default: def };
}

// `lpstat -o` -> [{id, printer, user, size}] ("Name-12  matt  2048  date").
function parseJobs(text) {
    var out = [];
    String(text || "").split("\n").forEach(function (line) {
        var m = /^(\S+)-(\d+)\s+(\S+)\s+(\d+)/.exec(line);
        if (m)
            out.push({ id: m[1] + "-" + m[2], printer: m[1], user: m[3], size: Number(m[4]) });
    });
    return out;
}

// Where a printer is reached from, by its device URI.
function connection(device) {
    var u = String(device || "");
    if (/^usb:/.test(u))
        return "USB";
    if (/^(dnssd|ipp|ipps|http|https|socket|lpd|implicitclass):/.test(u))
        return "Network";
    return u ? "Other" : DASH;
}

// "Brother%20HL-L2370DW%20series._ipp._tcp.local" -> "Brother HL-L2370DW series";
// usb://Brother/HL-L2370DW%20series?serial=1 -> "Brother HL-L2370DW series".
function deviceTitle(uri) {
    var u = String(uri || "");
    var m = /^dnssd:\/\/([^/?]+)/.exec(u);
    var raw = "";
    if (m) {
        raw = m[1].replace(/\._(ipps?|printer|pdl-datastream)\._tcp\.local\.?$/, "");
    } else if ((m = /^usb:\/\/([^/?]+)\/([^?]*)/.exec(u))) {
        raw = m[1] + " " + m[2];
    } else if ((m = /^ipps?:\/\/([^/?:]+)/.exec(u))) {
        raw = m[1];
    }
    try {
        raw = decodeURIComponent(raw);
    } catch (e) {
        // keep it as it was
    }
    return raw.trim() || u;
}

// A queue name from a title: "Brother HL-L2370DW series" -> "Brother_HL-L2370DW_series".
function suggestName(title) {
    var n = String(title || "").trim().replace(/[^A-Za-z0-9_-]+/g, "_").replace(/^_+|_+$/g, "");
    return n.slice(0, 60);
}

// `lpinfo -v` -> [{uri, title, name, kind}]. Lines are "<class> <uri>";
// scheme-only entries ("network ipps") are not devices. A device whose
// suggested name an existing queue already has is left out.
function parseScan(text, existing) {
    var have = {};
    (existing || []).forEach(function (n) { have[String(n).toLowerCase()] = true; });
    var seen = {};
    var out = [];
    String(text || "").split("\n").forEach(function (line) {
        var m = /^(?:network|direct)\s+(\S+)\s*$/.exec(line);
        if (!m || !validUri(m[1]) || seen[m[1]])
            return;
        var title = deviceTitle(m[1]);
        var name = suggestName(title);
        if (!validName(name) || have[name.toLowerCase()])
            return;
        seen[m[1]] = true;
        out.push({ uri: m[1], title: title, name: name, kind: connection(m[1]) });
    });
    return out;
}

function stateLabel(printer, isDefault) {
    var s = printer.state === "printing" ? "Printing…"
        : printer.state === "paused" ? (printer.reason ? "Paused · " + printer.reason : "Paused")
        : "Idle";
    return isDefault ? s + " · Default" : s;
}

// An administrator-only command failed: say so, else show its message.
function failure(stderr) {
    var t = String(stderr || "").trim();
    if (/not authori[sz]ed|forbidden|unauthori[sz]ed|permission denied|client-error-not-possible.*admin/i.test(t))
        return "This needs a CUPS administrator: put your user in the wheel or lpadmin group.";
    return t.split("\n")[0] || "The command failed.";
}
