-- Title bars for windows that draw none, from the hyprbars plugin. Only
-- X11 windows get one: Wayland apps either draw their own header bar
-- (GTK, Firefox, Ghostty with window-decoration = client) or are better
-- left alone than given a second one. Dragging the bar moves the window.

-- Hyprland loads plugins after it has parsed the config and then parses it
-- again, so everything that needs the plugin runs only on the second pass.
hl.plugin.load(settings.titleBars.plugin)

if hl.plugin.hyprbars then
    hl.config({
        plugin = {
            hyprbars = {
                bar_height            = 30,
                bar_color             = "rgba(2b2b2bf2)",
                ["col.text"]          = "rgb(f2f2f2)",
                bar_text_size         = 11,
                bar_text_align        = "left",
                bar_padding           = 12,
                bar_button_padding    = 8,
                bar_part_of_window    = true,
                bar_buttons_alignment = settings.titleBars.alignment,
                on_double_click       = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
            },
        },
    })

    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)", fg_color = "rgb(f2f2f2)", size = 14, icon = "-",
        action = [[hyprctl eval 'orchard.park(hl.get_active_window(), "minimized")']],
    })
    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)", fg_color = "rgb(f2f2f2)", size = 14, icon = "+",
        action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
    })
    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)", fg_color = "rgb(ff6b6b)", size = 14, icon = "x",
        action = "hyprctl dispatch 'hl.dsp.window.close()'",
    })

    hl.window_rule({
        name = "orchard-bars-x11-only",
        match = { xwayland = false },
        ["hyprbars:no_bar"] = true,
    })
end
