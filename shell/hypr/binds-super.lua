-- Without Toshy, physical Super is ⌘: the prelude binds cmd = SUPER and
-- ccmd = SUPER + CTRL (Ctrl+Cmd), so the shared binds above are Super chords.
-- These add the macOS shortcuts that need Shift or have no Ctrl+Cmd form.

-- Cmd+Shift+Tab steps the switcher backwards.
hl.bind("SUPER + SHIFT + TAB", hl.dsp.exec_cmd("qs ipc call switcher prev"))
-- Cmd+Shift+` steps the front app's windows backwards.
hl.bind("SUPER + SHIFT + grave", cycle_app_windows(-1))

-- Screenshots (Cmd+Shift+3 whole screen, Cmd+Shift+4 region) to
-- ~/Pictures/Screenshots, also copied to the clipboard.
hl.bind("SUPER + SHIFT + 3", hl.dsp.exec_cmd("orchard-screenshot full"))
hl.bind("SUPER + SHIFT + 4", hl.dsp.exec_cmd("orchard-screenshot area"))

-- Terminal (Cmd+Return).
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(settings.terminal))
