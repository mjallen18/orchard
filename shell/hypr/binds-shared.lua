-- Minimise (Cmd+M): park the window on a hidden special workspace.
hl.bind(cmd .. " + M", function() orchard.park(hl.get_active_window(), "minimized") end)

-- Hide (Cmd+H): park every window of the active window's class.
hl.bind(cmd .. " + H", function()
    local active = hl.get_active_window()
    if active then orchard.hide(active.class) end
end)

-- Cmd+Option+H brings every minimised/hidden window, of all apps, back to
-- the active workspace; the Dock does it per app (toshy: Cmd+Option+H, sent
-- as the Ctrl+Cmd+H chord; super: Super+Ctrl+H).
hl.bind(ccmd .. " + H", function()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then return end
    for _, w in ipairs(hl.get_windows({})) do
        local wws = w.workspace
        if wws and wws.special then
            orchard.move(w, ws.id)
        end
    end
end)

-- Fullscreen: Ctrl+Cmd+F is true fullscreen (bar hidden); Ctrl+Cmd+Z is the
-- green-button zoom (maximised, bar stays visible).
hl.bind(ccmd .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(ccmd .. " + Z", hl.dsp.window.fullscreen({ mode = "maximized" }))

-- Lock screen (Ctrl+Cmd+Q).
hl.bind(ccmd .. " + Q", hl.dsp.exec_cmd("loginctl lock-session"))

-- Quit (Cmd+Q): close every window of the front app, as App menu > Quit
-- does (apps may still ask to save).
hl.bind(cmd .. " + Q", function()
    local w = hl.get_active_window()
    if w then orchard.quit(w.class) end
end)

-- Cmd+Tab / Cmd+Space drive the shell's switcher and Spotlight over Quickshell IPC.
--
-- The switcher commits when it sees Cmd released, but a quick Cmd+Tab can
-- let go of Cmd before its surface has keyboard focus, and it then waits
-- for a click. So Hyprland watches the keys too: once no Ctrl or Super key
-- is down (Toshy sends physical Cmd as Right Ctrl; without Toshy Cmd is
-- Super; in `windows` mode the held key is Alt), it tells the switcher. A release it already saw is a no-op.
local CMD_KEYS = release_keys -- per keybindings mode, see lib/render.nix
local watching_cmd = false
local function watch_cmd_release()
    if watching_cmd then return end
    watching_cmd = true
    local function poll()
        for _, k in ipairs(CMD_KEYS) do
            if hl.is_key_down(k) then
                hl.timer(poll, { timeout = 30, type = "oneshot" })
                return
            end
        end
        watching_cmd = false
        hl.exec_cmd("qs ipc call switcher release")
    end
    -- The first look comes after the switcher has had the step itself.
    hl.timer(poll, { timeout = 60, type = "oneshot" })
end
local function switcher_step(dir)
    return function()
        hl.exec_cmd("qs ipc call switcher " .. dir)
        watch_cmd_release()
    end
end
hl.bind(cmd .. " + TAB", switcher_step("next"))
hl.bind(ccmd .. " + TAB", switcher_step("prev"))
hl.bind(cmd .. " + SPACE", hl.dsp.exec_cmd("qs ipc call spotlight toggle"))
-- Ctrl+Cmd+V: the clipboard history (clipboard.history), in Spotlight.
hl.bind(ccmd .. " + V", hl.dsp.exec_cmd("qs ipc call spotlight clipboard"))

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
-- Spaces: Left/Right go to the neighbouring Space, 1-9 to Desktop n. The
-- mode files pick the modifiers: `switch` changes Space, `move` takes the
-- front window along.
local function space_binds(switch, move)
    local function each(mods, fn)
        hl.bind(mods .. " + left",  function() fn("prev") end)
        hl.bind(mods .. " + right", function() fn("next") end)
        for n = 1, 9 do
            hl.bind(mods .. " + " .. n, function() fn(n) end)
        end
    end
    each(switch, orchard.space)
    each(move, function(t) orchard.move_to_space(hl.get_active_window(), t) end)
end
