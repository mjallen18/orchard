-- Without Toshy, physical Super is ⌘: the prelude binds cmd = SUPER and
-- ccmd = SUPER + CTRL (Ctrl+Cmd), so the shared binds above are Super chords.
-- These add the macOS shortcuts that need Shift or have no Ctrl+Cmd form.

-- Cmd+Shift+Tab steps the switcher backwards.
hl.bind("SUPER + SHIFT + TAB", switcher_step("prev"))
-- Cmd+Shift+` steps the front app's windows backwards.
hl.bind("SUPER + SHIFT + grave", cycle_app_windows(-1))

-- Screenshots (Cmd+Shift+3 whole screen, Cmd+Shift+4 region) to
-- ~/Pictures/Screenshots, also copied to the clipboard.
hl.bind("SUPER + SHIFT + 3", hl.dsp.exec_cmd("orchard-screenshot full"))
hl.bind("SUPER + SHIFT + 4", hl.dsp.exec_cmd("orchard-screenshot area"))
-- Cmd+Shift+5: the shell's screenshot and recording toolbar.
hl.bind("SUPER + SHIFT + 5", hl.dsp.exec_cmd("qs ipc call screenshot toolbar"))

-- Force Quit (Cmd+Option+Esc).
hl.bind("SUPER + ALT + Escape", hl.dsp.exec_cmd("qs ipc call forcequit open"))

-- Terminal (Cmd+Return).
hl.bind("SUPER + RETURN", hl.dsp.exec_cmd(settings.terminal))

-- Cmd+W closes the front window. Under Toshy, Cmd+W reaches the app as its
-- own Ctrl+W (close tab or window), so this is super mode only.
hl.bind("SUPER + W", function()
    local w = hl.get_active_window()
    if w then hl.dispatch(hl.dsp.window.close({ window = w })) end
end)
-- Spaces: Cmd+Option+Left/Right and Cmd+Option+1-9 switch, plus Shift to
-- take the front window along. macOS uses Ctrl, but Ctrl+arrows are word
-- navigation and Ctrl+1-9 tab keys in Linux apps, and in `super` mode
-- Option+arrows don't replace them.
space_binds("SUPER + ALT", "SUPER + ALT + SHIFT")
