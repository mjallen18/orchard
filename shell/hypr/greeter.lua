-- Login-screen compositor (Hyprland 0.57 Lua API): a bare session that runs
-- the Quickshell greeter (greeter.qml) as greetd's `greeter` user and exits
-- when it does. Verified by checks.<system>.shell (--verify-config).
-- renderGreeter (lib/render.nix) puts `settings` (the keyboard layout) and
-- the monitors above this file and fills in its three store-path
-- placeholders; the check verifies the result.
--
-- Hyprland 0.57 sources used (nixpkgs#hyprland.src, v0.57.2):
--   * start-up exec: example/hyprland.lua, "AUTOSTART":
--       hl.on("hyprland.start", function () hl.exec_cmd(...) end)
--     (event name in src/config/lua/LuaEventHandler.cpp; hl.exec_cmd in
--     src/config/lua/bindings/LuaBindingsDispatchers.cpp).
--   * exit: `hyprctl dispatch 'hl.dsp.exit()'`, the example's own logout bind
--     (example/hyprland.lua, mainMod + M); hl.dsp.exit is dsp_exit ->
--     Actions::exit() -> stopCompositor() (src/config/shared/actions).
--   * No binds: nothing here can be reached from the keyboard, only the
--     greeter's own window gets input.

-- apple-cursor is in the system profile, so the greeter user finds it too.
hl.env("XCURSOR_THEME", "macOS")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.config({
    decoration = {
        blur = {
            enabled  = true,
            size     = 20,
            passes   = 3,
            vibrancy = 0.2,
            noise    = 0.01,
        },
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        -- Started by greetd as plain `Hyprland` (not start-hyprland, whose
        -- crash restart loads the stock safe-mode config); silences the
        -- "launched without start-hyprland" warning (ConfigValues.cpp).
        disable_watchdog_warning = true,
    },

    input = {
        -- The session's layout (settings.xkb, from lib/render.nix).
        kb_layout  = settings.xkb.layout,
        kb_variant = settings.xkb.variant,
        kb_options = settings.xkb.options,
        touchpad = {
            natural_scroll       = true,
            clickfinger_behavior = true,
        },
    },
})

---------------------
---- GREETER RUN ----
---------------------

-- The greeter user's HOME is /var/empty (NixOS creates no home for it), so
-- Quickshell's and Qt's cache/state/data dirs go to the per-session runtime
-- dir instead. When Quickshell ends (after Greetd.launch, or if it crashes)
-- Hyprland exits, which is what lets greetd start the real session (or, after
-- a crash, restart the greeter).
hl.on("hyprland.start", function()
    hl.exec_cmd([[sh -c '
        export PATH=@hyprland@/bin:$PATH
        export XDG_CACHE_HOME="$XDG_RUNTIME_DIR/cache" XDG_STATE_HOME="$XDG_RUNTIME_DIR/state" XDG_DATA_HOME="$XDG_RUNTIME_DIR/data"
        export QS_ICON_THEME=WhiteSur-dark
        # Watchdog: a QML load failure leaves quickshell alive with no window,
        # so Hyprland would never exit. If no "orchard-greeter" layer exists
        # after 20 s, kill quickshell; the exit below then runs and greetd
        # restarts the greeter. After a successful launch quickshell is gone
        # and this subshell is killed with the session, so it cannot fire late.
        @quickshell@/bin/quickshell -p @qml@/greeter.qml &
        qs=$!
        (
            sleep 20
            kill -0 $qs 2>/dev/null || exit 0
            hyprctl -j layers | grep -q orchard-greeter || kill $qs
        ) &
        wd=$!
        wait $qs
        kill $wd 2>/dev/null
        hyprctl dispatch "hl.dsp.exit()"
    ']])
end)
