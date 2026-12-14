# Compositor chords for the macOS-like Hyprland session.
#
# Why: inside Toshy, physical Cmd is Right Ctrl ("RC") in every context, but
# physical Ctrl is Super in GUI windows and stays Ctrl ("LC") in terminals, so
# the compositor cannot tell Cmd+H from Ctrl+H (or Cmd+Space from anything)
# from what it receives. These rules turn each compositor shortcut into a chord
# nothing else produces: Super+Alt+Ctrl+<key> for Cmd+<key>, and
# Super+Alt+Ctrl+Shift+<key> for Ctrl+Cmd+<key>. The hyprland.lua rendered
# with keybindings = "toshy" binds exactly those. Only active in a Hyprland
# session, so Plasma is unaffected.
#
# Managed by Nix (modules/home.nix); do not edit in place.

if DESKTOP_ENV == 'hyprland':
    keymap("Orchard: compositor chords", {
        C("RC-Tab"):            C("Super-Alt-C-Tab"),
        C("Shift-RC-Tab"):      C("Super-Alt-C-Shift-Tab"),
        C("RC-Space"):          C("Super-Alt-C-Space"),
        # Cmd+` / Cmd+Shift+`: the front app's next / previous window.
        C("RC-Grave"):          C("Super-Alt-C-Grave"),
        C("Shift-RC-Grave"):    C("Super-Alt-C-Shift-Grave"),
        C("RC-h"):              C("Super-Alt-C-h"),
        C("RC-m"):              C("Super-Alt-C-m"),
        # Cmd+Q: quit the front app. Toshy's General GUI sends Alt+F4,
        # which only a few apps act on under Hyprland.
        C("RC-q"):              C("Super-Alt-C-q"),
        # Cmd+Shift+3 / Cmd+Shift+4 / Cmd+Shift+5: screenshots.
        C("Shift-RC-3"):        C("Super-Alt-C-3"),
        C("Shift-RC-4"):        C("Super-Alt-C-4"),
        C("Shift-RC-5"):        C("Super-Alt-C-4"),
        # Cmd+Option+H: restore every minimised/hidden window.
        C("RC-Alt-h"):          C("Super-Alt-C-Shift-h"),
        # Cmd+Option+Esc: Force Quit.
        C("RC-Alt-Esc"):        C("Super-Alt-C-Shift-Esc"),
        # Ctrl+Cmd: physical Ctrl is Super in GUI windows, LC in terminals.
        C("Super-RC-f"):        C("Super-Alt-C-Shift-f"),
        C("LC-RC-f"):           C("Super-Alt-C-Shift-f"),
        C("Super-RC-z"):        C("Super-Alt-C-Shift-z"),
        C("LC-RC-z"):           C("Super-Alt-C-Shift-z"),
        C("Super-RC-q"):        C("Super-Alt-C-Shift-q"),
        C("LC-RC-q"):           C("Super-Alt-C-Shift-q"),
        C("Super-RC-Left"):     C("Super-Alt-C-Shift-Left"),
        C("LC-RC-Left"):        C("Super-Alt-C-Shift-Left"),
        C("Super-RC-Right"):    C("Super-Alt-C-Shift-Right"),
        C("LC-RC-Right"):       C("Super-Alt-C-Shift-Right"),
        # Spaces: Ctrl+Left/Right and Ctrl+1-9 switch, Ctrl+Option with the
        # same keys moves the front window there. Physical Ctrl again: Super
        # in GUI windows, LC in terminals.
        **{C(ctl + k): C(out + k)
           for ctl, out in (("Super-", "Super-Alt-Shift-"),
                            ("LC-", "Super-Alt-Shift-"),
                            ("Super-Alt-", "Super-C-Shift-"),
                            ("LC-Alt-", "Super-C-Shift-"))
           for k in ["Left", "Right"] + [str(n) for n in range(1, 10)]},
    }, when = lambda ctx:
        cnfg.screen_has_focus and
        not ctx_app_is_remote
    )
