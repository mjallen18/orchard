-- Toshy makes physical Cmd = Right Ctrl, but physical Ctrl is Super in GUI
-- windows and plain Ctrl in terminals (toshy_config.py l.2439-2452 vs
-- l.2549-2570), so what Hyprland receives for Cmd+X differs per window and
-- collides with real Ctrl chords (Ctrl+H, Ctrl+M, Ctrl+Tab...). Instead, the
-- keymap in toshy/hyprland-slice.py (spliced into Toshy's user_apps slice by
-- modules/home.nix) rewrites each shortcut below, in every
-- context, to a chord nothing else produces:
--   Cmd+<key>        -> SUPER+ALT+CTRL+<key>
--   Ctrl+Cmd+<key>   -> SUPER+ALT+CTRL+SHIFT+<key>
-- Without Toshy running these shortcuts simply don't exist (by design).

-- Screenshots (Cmd+Shift+3 whole screen, Cmd+Shift+4 region, Cmd+Shift+5 the
-- toolbar) to ~/Pictures/Screenshots, also copied to the clipboard.
hl.bind(cmd .. " + 3", hl.dsp.exec_cmd("orchard-screenshot full"))
hl.bind(cmd .. " + 4", hl.dsp.exec_cmd("orchard-screenshot area"))
hl.bind(cmd .. " + 5", hl.dsp.exec_cmd("qs ipc call screenshot toolbar"))

-- Escape hatches that work without Toshy (physical Cmd is SUPER then):
-- Cmd+Space launcher, Cmd+Return terminal, Cmd+Shift+3/4/5 screenshots.
-- With Toshy running these are physical Ctrl chords in GUI windows only.
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs ipc call spotlight toggle"))
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(settings.terminal))
hl.bind("SUPER + SHIFT + 3", hl.dsp.exec_cmd("orchard-screenshot full"))
hl.bind("SUPER + SHIFT + 4", hl.dsp.exec_cmd("orchard-screenshot area"))
hl.bind("SUPER + SHIFT + 5", hl.dsp.exec_cmd("qs ipc call screenshot toolbar"))

-- Mission Control on Ctrl+Up: physical Ctrl reaches Hyprland as SUPER in
-- GUI windows. Only here: in `super` mode Super+Up is Cmd+Up, which
-- belongs to the app.
hl.bind("SUPER + UP", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))

-- Force Quit (Cmd+Option+Esc; the slice sends it as the Ctrl+Cmd+Esc chord).
hl.bind(ccmd .. " + Escape", hl.dsp.exec_cmd("qs ipc call forcequit open"))

-- Cmd+Shift+` steps the front app's windows backwards (the slice sends
-- it as the Ctrl+Cmd+` chord).
hl.bind(ccmd .. " + grave", cycle_app_windows(-1))

-- Alt+F4 closes the front window, as GNOME and Plasma do: Toshy sends it for
-- Cmd+W in some dialogs (and as Cmd+Q where the slice doesn't apply, e.g.
-- remote apps), expecting the desktop to act on it.
hl.bind("ALT + F4", function()
    local w = hl.get_active_window()
    if w then hl.dispatch(hl.dsp.window.close({ window = w })) end
end)
-- Spaces, macOS's keys: Ctrl+Left/Right and Ctrl+1-9 switch, Ctrl+Option
-- with the same keys takes the front window along. Physical Ctrl differs
-- per window under Toshy, and Toshy itself sends Ctrl+arrows for
-- Option+arrows, so the slice turns these into chords of their own:
--   Ctrl+<key>         -> SUPER+ALT+SHIFT+<key>
--   Ctrl+Option+<key>  -> SUPER+CTRL+SHIFT+<key>
space_binds("SUPER + ALT + SHIFT", "SUPER + CTRL + SHIFT")
