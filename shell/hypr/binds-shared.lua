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

-- Cmd+` / Cmd+Shift+`: step through the front app's windows (Cmd+Tab only
-- switches apps). Parked (minimised/hidden) windows are skipped. The order
-- is fixed (by stable_id), so repeated presses visit every window.
local function cycle_app_windows(dir)
    return function()
        local a = hl.get_active_window()
        if not a then return end
        local list = {}
        for _, w in ipairs(hl.get_windows({ class = a.class })) do
            local ws = w.workspace
            if w.mapped and ws and not ws.special then table.insert(list, w) end
        end
        if #list < 2 then return end
        table.sort(list, function(x, y) return tostring(x.stable_id) < tostring(y.stable_id) end)
        local at = 1
        for i, w in ipairs(list) do
            if w.address == a.address then at = i end
        end
        local sel = "address:" .. list[(at - 1 + dir) % #list + 1].address
        hl.dispatch(hl.dsp.focus({ window = sel }))
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = sel }))
    end
end
hl.bind(cmd .. " + grave", cycle_app_windows(1))

-- Snap to the left / right half of the screen (base.lua's snap_to).
hl.bind(ccmd .. " + left",  function() snap_to(hl.get_active_window(), nil, "left") end)
hl.bind(ccmd .. " + right", function() snap_to(hl.get_active_window(), nil, "right") end)
