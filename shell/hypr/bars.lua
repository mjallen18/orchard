-- Title bars for windows that draw none, from the hyprbars plugin. Only
-- X11 windows get one: Wayland apps either draw their own header bar
-- (GTK, Firefox, Ghostty with window-decoration = client) or are better
-- left alone than given a second one. Dragging the bar moves the window.

-- Hyprland loads plugins after it has parsed the config and then parses it
-- again, so everything that needs the plugin runs only on the second pass.
hl.plugin.load(settings.titleBars.plugin)

if hl.plugin.hyprbars then
    -- Light or dark. orchard-theme writes the mode to dconf before it calls
    -- orchard.bars_theme(mode) (at start, on a change, after a reload), so
    -- the config reads it here. Buttons cannot be recoloured once added, so
    -- a change of mode reloads the config to add them again.
    local function dconf_mode()
        local ok, mode = pcall(function()
            local f = io.popen("dconf read /org/gnome/desktop/interface/color-scheme 2>/dev/null")
            if not f then return "dark" end
            local out = f:read("*a") or ""
            f:close()
            return out:find("light") and "light" or "dark"
        end)
        return ok and mode or "dark"
    end
    local loaded = dconf_mode()
    local light = loaded == "light"
    local fg = light and "rgb(3a3a3c)" or "rgb(f2f2f2)"
    local close_fg = light and "rgb(d70015)" or "rgb(ff6b6b)"

    function orchard.bars_theme(mode)
        if mode ~= loaded then hl.exec_cmd("hyprctl reload") end
    end

    hl.config({
        plugin = {
            hyprbars = {
                bar_height            = 30,
                bar_color             = light and "rgba(ececece6)" or "rgba(2b2b2bf2)",
                ["col.text"]          = fg,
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
        bg_color = "rgba(00000000)", fg_color = fg, size = 14, icon = "-",
        action = [[hyprctl eval 'orchard.park(hl.get_active_window(), "minimized")']],
    })
    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)", fg_color = fg, size = 14, icon = "+",
        action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
    })
    hl.plugin.hyprbars.add_button({
        bg_color = "rgba(00000000)", fg_color = close_fg, size = 14, icon = "x",
        action = "hyprctl dispatch 'hl.dsp.window.close()'",
    })

    hl.window_rule({
        name = "orchard-bars-x11-only",
        match = { xwayland = false },
        ["hyprbars:no_bar"] = true,
    })
end
