-- Windows-style shortcuts: Ctrl stays the apps' modifier and Super is the
-- Windows key. The Mac chords binds-shared binds are parked on chords nobody
-- presses (see the `windows` prelude in lib/render.nix), so nothing below
-- collides with them.

-- Alt+Tab / Alt+Shift+Tab: the app switcher; it commits when Alt is released.
hl.bind("ALT + TAB", switcher_step("next"))
hl.bind("ALT + SHIFT + TAB", switcher_step("prev"))
-- Alt+` / Alt+Shift+` step through the front app's windows.
hl.bind("ALT + grave", cycle_app_windows(1))
hl.bind("ALT + SHIFT + grave", cycle_app_windows(-1))

-- Alt+F4 closes the front window.
hl.bind("ALT + F4", function()
    local w = hl.get_active_window()
    if w then hl.dispatch(hl.dsp.window.close({ window = w })) end
end)

-- Win+Tab: Mission Control (Task View). Win+S: Spotlight (Search).
hl.bind("SUPER + TAB", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
hl.bind("SUPER + S", hl.dsp.exec_cmd("qs ipc call spotlight toggle"))

-- Win+L locks; Ctrl+Shift+Esc is Task Manager, here Force Quit.
hl.bind("SUPER + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("qs ipc call forcequit open"))

-- Win+Left / Right snap to a half, Win+Up zooms (maximised, bar visible),
-- Win+Down minimises. Win+Shift+Up is true fullscreen.
hl.bind("SUPER + left",  function() snap_to(hl.get_active_window(), nil, "left") end)
hl.bind("SUPER + right", function() snap_to(hl.get_active_window(), nil, "right") end)
hl.bind("SUPER + UP", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind("SUPER + SHIFT + UP", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("SUPER + DOWN", function() orchard.park(hl.get_active_window(), "minimized") end)

-- Win+M minimises, Win+Shift+M brings every minimised/hidden window back to
-- the active workspace.
hl.bind("SUPER + M", function() orchard.park(hl.get_active_window(), "minimized") end)
hl.bind("SUPER + SHIFT + M", function()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then return end
    for _, w in ipairs(hl.get_windows({})) do
        local wws = w.workspace
        if wws and wws.special then orchard.move(w, ws.id) end
    end
end)

-- Virtual desktops: Win+Ctrl+Left/Right switch, Win+Ctrl+1-9 jump; adding
-- Shift takes the front window along.
space_binds("SUPER + CTRL", "SUPER + CTRL + SHIFT")

-- Screenshots: Print is the whole screen, Win+Shift+S a region (both go to
-- ~/Pictures/Screenshots and the clipboard).
hl.bind("Print", hl.dsp.exec_cmd("orchard-screenshot full"))
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("orchard-screenshot area"))

-- Terminal: the Linux desktop's Ctrl+Alt+T.
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd(settings.terminal))
