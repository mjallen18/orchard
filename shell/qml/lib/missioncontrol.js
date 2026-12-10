.pragma library

// Mission Control: pure layout and model helpers. The surface gathers windows
// and workspaces from Hyprland; every decision about where things go is here.

// Normal (non-special) workspace ids are positive.
function isNormal(id) {
    return typeof id === "number" && id > 0;
}

// "Desktop 1", "Desktop 2", ... by position in the Spaces bar, as macOS
// numbers them (not by Hyprland id, which can have gaps).
function desktopLabel(index) {
    return "Desktop " + (index + 1);
}

// The workspaces the Spaces bar shows: normal workspaces on the monitor,
// sorted by id. wsList is [{id, monitor}].
function spaces(wsList, monitor) {
    return (wsList || []).filter(function (w) {
        return isNormal(w.id) && (!monitor || w.monitor === monitor);
    }).map(function (w) {
        return w.id;
    }).sort(function (a, b) {
        return a - b;
    });
}

// Id for a new desktop ("+"): one past the highest id in use anywhere, so it
// never lands on a workspace another monitor holds.
function newSpaceId(allIds) {
    var max = 0;
    (allIds || []).forEach(function (id) {
        if (isNormal(id) && id > max)
            max = id;
    });
    return max + 1;
}

// Rows for n windows: try every row count, keep the one whose cells allow the
// largest scale for the windows' average shape. Ties go to fewer rows.
function bestRows(wins, area, gap) {
    var n = wins.length;
    var best = 1;
    var bestScale = -1;
    for (var rows = 1; rows <= n; rows++) {
        var cols = Math.ceil(n / rows);
        var cw = (area.w - (cols - 1) * gap) / cols;
        var ch = (area.h - (rows - 1) * gap) / rows;
        if (cw <= 0 || ch <= 0)
            break;
        var s = Infinity;
        for (var i = 0; i < n; i++)
            s = Math.min(s, cw / wins[i].w, ch / wins[i].h);
        if (s > bestScale + 1e-9) {
            bestScale = s;
            best = rows;
        }
    }
    return best;
}

// Exposé layout. wins: [{key, x, y, w, h}] in real (logical) coordinates.
// area: {x, y, w, h} to lay out in. Windows keep their spatial order (top to
// bottom into rows, left to right within a row), each scaled to fit its cell
// and never enlarged past maxScale; rows are centred. Returns
// [{key, x, y, w, h}] in the order given.
function layout(wins, area, gap, maxScale) {
    var list = (wins || []).filter(function (w) {
        return w && w.w > 0 && w.h > 0;
    });
    var n = list.length;
    if (n === 0)
        return [];
    var g = gap || 0;
    var cap = maxScale || 1;
    var rows = bestRows(list, area, g);
    var cols = Math.ceil(n / rows);
    rows = Math.ceil(n / cols);
    var cw = (area.w - (cols - 1) * g) / cols;
    var ch = (area.h - (rows - 1) * g) / rows;

    var order = list.slice().sort(function (a, b) {
        return (a.y + a.h / 2) - (b.y + b.h / 2) || (a.x + a.w / 2) - (b.x + b.w / 2);
    });
    var placed = {};
    var top = area.y + (area.h - (rows * ch + (rows - 1) * g)) / 2;
    for (var r = 0; r < rows; r++) {
        var row = order.slice(r * cols, (r + 1) * cols).sort(function (a, b) {
            return (a.x + a.w / 2) - (b.x + b.w / 2);
        });
        var sized = row.map(function (w) {
            var s = Math.min(cw / w.w, ch / w.h, cap);
            return { key: w.key, w: w.w * s, h: w.h * s };
        });
        var rowW = sized.reduce(function (t, s) {
            return t + s.w;
        }, 0) + (sized.length - 1) * g;
        var x = area.x + (area.w - rowW) / 2;
        var cy = top + r * (ch + g) + ch / 2;
        sized.forEach(function (s) {
            placed[s.key] = { key: s.key, x: Math.round(x), y: Math.round(cy - s.h / 2), w: Math.round(s.w), h: Math.round(s.h) };
            x += s.w + g;
        });
    }
    return list.map(function (w) {
        return placed[w.key];
    });
}

// A window's rectangle inside a desktop thumbnail: its geometry relative to
// the monitor, scaled to the thumbnail. mon: {x, y, w, h}; thumb: {w, h}.
function miniRect(win, mon, thumb) {
    var sx = thumb.w / mon.w;
    var sy = thumb.h / mon.h;
    return {
        x: Math.round((win.x - mon.x) * sx),
        y: Math.round((win.y - mon.y) * sy),
        w: Math.max(1, Math.round(win.w * sx)),
        h: Math.max(1, Math.round(win.h * sy))
    };
}

// Lua that switches the focused monitor to a workspace (an existing one or a
// new id: Hyprland creates it).
function switchLua(id) {
    if (!isNormal(id))
        return "";
    return 'hl.dispatch(hl.dsp.focus({ workspace = "' + id + '" }))';
}
