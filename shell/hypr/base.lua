-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- Apple cursor (apple-cursor, appearance in modules/home.nix).
hl.env("XCURSOR_THEME", "macOS")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in          = 0,
        gaps_out         = 0,
        border_size      = 0,
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 12,
        rounding_power   = 3,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        -- Inactive windows dim slightly, like macOS.
        dim_inactive     = true,
        dim_strength     = 0.06,

        -- Soft, large, offset-down shadow; inactive windows get a lighter one.
        shadow = {
            enabled        = true,
            range          = 40,
            render_power   = 3,
            offset         = "0 14",
            color          = "rgba(00000066)",
            color_inactive = "rgba(00000033)",
        },

        -- Tuned against macOS 27's clearer Liquid Glass: a lighter blur
        -- that keeps the wallpaper readable, without Hyprland's default
        -- contrast cut that greys it out.
        blur = {
            enabled    = true,
            size       = 8,
            passes     = 3,
            contrast   = 1.05,
            brightness = 1.08,
            vibrancy   = 0.3,
            noise      = 0.01,
        },
    },

    animations = {
        enabled = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        -- A crashed lock program leaves the session locked; a restarted one
        -- can take the lock over instead of the screen staying black.
        allow_session_lock_restore = true,
    },

    input = {
        kb_layout    = "us",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = true,
            -- Two-finger click = right-click, as on macOS. Off, Hyprland picks
            -- libinput's corner button areas, so a two-finger click is a left click.
            clickfinger_behavior = true,
        },
    },

    gestures = {
        workspace_swipe_distance = 300,
    },
})

-- Core Animation's default timing function (kCAMediaTimingFunctionDefault).
-- Keep in step with Tokens.easing in the shell. The previous (0.32, 0.72,
-- 0, 1) moved most of the distance in the first few frames and read as a
-- low frame rate.
hl.curve("macos", { type = "bezier", points = { {0.25, 0.1}, {0.25, 1} } })

-- Windows open with a 0.3 s scale-from-0.9 + fade (speed is in 100 ms units).
hl.animation({ leaf = "windows",       enabled = true, speed = 3, bezier = "macos" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 3, bezier = "macos", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3, bezier = "macos", style = "popin 90%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3, bezier = "macos" })
-- Workspaces slide horizontally in 0.35 s.
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3.5, bezier = "macos", style = "slide" })
-- Shell surfaces fade rather than pop.
hl.animation({ leaf = "layers",        enabled = true, speed = 3, bezier = "macos", style = "fade" })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Every window floats. Centring and the 60% x 70% default size apply only to
-- ordinary top-level windows: modal dialogs (file pickers, auth prompts) keep
-- the size they ask for. Rules apply in order, so this one wins for floating.
hl.window_rule({
    name  = "orchard-float-everything",
    match = { class = ".*" },
    float = true,
})
hl.window_rule({
    name   = "orchard-center-and-size-toplevels",
    match  = { class = ".*", modal = false },
    center = true,
    size   = "(monitor_w*0.6) (monitor_h*0.7)",
})
-- The shell's System Settings window keeps macOS's fixed width.
hl.window_rule({
    name  = "orchard-settings-size",
    match = { class = "^org\\.quickshell$", title = "^System Settings$" },
    size  = "715 620",
})

-- Shell surfaces: blur the backdrop and let fully transparent pixels through.
-- The shell must use exactly these layer namespaces.
for _, ns in ipairs({ "orchard-bar", "orchard-controlcentre", "orchard-menu", "orchard-dock", "orchard-spotlight", "orchard-switcher", "orchard-banners", "orchard-notifcentre", "orchard-osd" }) do
    hl.layer_rule({
        name         = ns .. "-blur",
        match        = { namespace = "^" .. ns .. "$" },
        blur         = true,
        ignore_alpha = 0.0,
    })
end

-- Mission Control animates its own thumbnails from the windows' real places;
-- a compositor fade on top would hide that.
hl.layer_rule({
    name    = "orchard-missioncontrol-noanim",
    match   = { namespace = "^orchard-missioncontrol$" },
    no_anim = true,
})

-- Drag / resize with Option + mouse (physical Ctrl reaches Hyprland as SUPER
-- in GUI windows under Toshy, and Ctrl-click must stay a right click).
hl.bind("ALT + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("ALT + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Three-finger horizontal swipe switches workspace.
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Media keys. Each changes the level itself (so it works with the shell
-- down), then shows the shell's volume / brightness overlay.
local function osd(cmd, kind)
    return hl.dsp.exec_cmd(cmd .. "; qs ipc call osd flash " .. kind)
end
hl.bind("XF86AudioRaiseVolume",  osd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", "volume"),  { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  osd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "volume"),       { locked = true, repeating = true })
hl.bind("XF86AudioMute",         osd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "volume"),      { locked = true })
hl.bind("XF86MonBrightnessUp",   osd("brightnessctl -e4 -n2 set 5%+", "display"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", osd("brightnessctl -e4 -n2 set 5%-", "display"),                  { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessUp",   osd("brightnessctl -d kbd_backlight set 10%+", "keyboard"),       { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", osd("brightnessctl -d kbd_backlight set 10%-", "keyboard"),       { locked = true, repeating = true })

-- Mission Control: the F3 key on Apple keyboards (XF86LaunchA), and Ctrl+Up.
-- Under Toshy physical Ctrl reaches Hyprland as SUPER in GUI windows, so
-- both chords are bound.
hl.bind("XF86LaunchA", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
hl.bind("CTRL + UP", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
hl.bind("SUPER + UP", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
