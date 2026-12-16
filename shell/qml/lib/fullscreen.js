.pragma library

// Which screens an app covers (Hyprland's fullscreen state 2, not a zoomed
// "maximized" window: the menu bar stays visible over that one). Pure.
//
// monitors: [{ name, workspace }], workspace = the id of the workspace the
//           monitor shows.
// clients:  [{ fullscreen, workspace, mapped, hidden }], as hyprctl's JSON
//           reports them.
// Returns { <monitor name>: true } for each covered monitor.
function covered(monitors, clients) {
    var out = {};
    for (var i = 0; i < monitors.length; i++) {
        for (var j = 0; j < clients.length; j++) {
            var c = clients[j];
            if (c.fullscreen === 2 && c.mapped !== false && !c.hidden
                    && c.workspace === monitors[i].workspace) {
                out[monitors[i].name] = true;
                break;
            }
        }
    }
    return out;
}

// How long the pointer must rest on the top edge before the bar comes down,
// ms: a slip along the edge must not raise it.
var REVEAL_DWELL_MS = 150;

// How long the pointer may be off the bar before it goes back up, ms.
var HIDE_DELAY_MS = 600;
