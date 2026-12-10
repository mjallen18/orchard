-- Minimise (Cmd+M): park the window on a hidden special workspace.
hl.bind(cmd .. " + M", hl.dsp.window.move({ workspace = "special:minimized", follow = false }))

-- Hide (Cmd+H): park every window of the active window's class.
hl.bind(cmd .. " + H", function()
    local active = hl.get_active_window()
    if not active then return end
    for _, w in ipairs(hl.get_windows({ class = active.class })) do
        hl.dispatch(hl.dsp.window.move({ workspace = "special:hidden", follow = false, window = w }))
    end
end)

-- Stopgap until the dock exists: Cmd+Option+H brings every minimised/hidden
-- window back to the active workspace (toshy: Cmd+Option+H, sent as the
-- Ctrl+Cmd+H chord; super: Super+Ctrl+H).
hl.bind(ccmd .. " + H", function()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then return end
    for _, w in ipairs(hl.get_windows({})) do
        local wws = w.workspace
        if wws and wws.special then
            hl.dispatch(hl.dsp.window.move({ workspace = ws.id, follow = false, window = w }))
        end
    end
end)

-- Fullscreen: Ctrl+Cmd+F is true fullscreen (bar hidden); Ctrl+Cmd+Z is the
-- green-button zoom (maximised, bar stays visible).
hl.bind(ccmd .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(ccmd .. " + Z", hl.dsp.window.fullscreen({ mode = "maximized" }))

-- Lock screen (Ctrl+Cmd+Q).
hl.bind(ccmd .. " + Q", hl.dsp.exec_cmd("loginctl lock-session"))

-- Cmd+Tab / Cmd+Space drive the shell's switcher and Spotlight over Quickshell IPC.
hl.bind(cmd .. " + TAB", hl.dsp.exec_cmd("qs ipc call switcher next"))
hl.bind(ccmd .. " + TAB", hl.dsp.exec_cmd("qs ipc call switcher prev"))
hl.bind(cmd .. " + SPACE", hl.dsp.exec_cmd("qs ipc call spotlight toggle"))

-- Snap to the left / right half of the monitor's usable area (below the bar,
-- inside any other reserved edges). Monitor x/y are logical; width/height
-- are physical pixels, hence the division by scale.
local BAR_H = 37 -- fallback if the reserved area is not readable (see Tokens.barHeight)
local function snap(side)
    return function()
        local w = hl.get_active_window()
        local m = w and w.monitor
        if not m then return end
        local r = m.reserved
        if type(r) ~= "table" then r = {} end
        -- hyprctl order is [left, top, right, bottom]; accept named keys too.
        local left   = r.left   or r[1] or 0
        local top    = r.top    or r[2] or 0
        local right  = r.right  or r[3] or 0
        local bottom = r.bottom or r[4] or 0
        if top == 0 then top = BAR_H end
        local lw = math.floor(m.width / m.scale)
        local lh = math.floor(m.height / m.scale)
        local half = math.floor((lw - left - right) / 2)
        local h = lh - top - bottom
        hl.dispatch(hl.dsp.window.resize({ x = half, y = h, relative = false, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = m.x + left + (side == "right" and half or 0), y = m.y + top, window = w }))
    end
end
hl.bind(ccmd .. " + left",  snap("left"))
hl.bind(ccmd .. " + right", snap("right"))
