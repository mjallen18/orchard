{
  config,
  lib,
  options,
  osConfig,
  pkgs,
  ...
}:
let
  cfg = config.programs.orchard;
  sysCfg = osConfig.programs.orchard;
  shellLib = import ../lib { inherit lib; };
  inherit (sysCfg) shellConfig;
  osEnabled = osConfig.programs.orchard.enable or false;
  # Both the shell and the lock screen (a separate process started by
  # hypridle) read the wallpaper from this variable.
  wallpaperEnv = lib.optional (cfg.wallpaper != null) "ORCHARD_WALLPAPER=\"${cfg.wallpaper}\"";
  # The binds launch Ghostty: install and configure it.
  ghosttyTerminal = lib.head (lib.splitString " " cfg.terminal) == "ghostty";
  # WhiteSur's accents (System Settings > Appearance > Accent colour).
  accentVariants = [
    "default"
    "purple"
    "pink"
    "red"
    "orange"
    "yellow"
    "green"
    "grey"
  ];
  # WhiteSur GTK in every accent, light and dark (not the solid variants).
  gtkTheme = pkgs.whitesur-gtk-theme.override {
    colorVariants = [
      "light"
      "dark"
    ];
    opacityVariants = [ "normal" ];
    themeVariants = accentVariants;
  };
  # WhiteSur's GTK 4 stylesheet lives in gtk.gresource, which GTK only
  # loads for a theme it applies by name; libadwaita apps never do, so an
  # import of its gtk.css finds nothing. Each variant's stylesheet and
  # assets are unpacked to plain files that gtk-4.0/gtk.css can import.
  gtk4Theme =
    pkgs.runCommand "whitesur-gtk4-unpacked" { nativeBuildInputs = [ pkgs.glib.dev ]; }
      ''
        for res in ${gtkTheme}/share/themes/*/gtk-4.0/gtk.gresource; do
          name=$(basename "$(dirname "$(dirname "$res")")")
          for path in $(gresource list "$res"); do
            file=$out/share/themes/$name/gtk-4.0/''${path#/org/gnome/theme/}
            mkdir -p "$(dirname "$file")"
            gresource extract "$res" "$path" > "$file"
          done
        done
      '';
  # WhiteSur's icon accents only recolour the folders, and building them
  # with the theme (themeVariants) takes over half an hour. So each one is a
  # small theme holding just its folders, inheriting WhiteSur, WhiteSur-light
  # or WhiteSur-dark: WhiteSur-purple-light and so on.
  iconAccents =
    pkgs.runCommand "whitesur-icon-accents" { inherit (pkgs.whitesur-icon-theme) src; }
      ''
        for accent in ${lib.concatStringsSep " " (lib.remove "default" accentVariants)}; do
          for variant in "" -light -dark; do
            dir=$out/share/icons/WhiteSur-$accent$variant
            mkdir -p $dir/places/scalable
            cp $src/colors/color-$accent/*.svg $dir/places/scalable/
            cat > $dir/index.theme <<EOF
        [Icon Theme]
        Name=WhiteSur-$accent$variant
        Comment=WhiteSur$variant with $accent folders
        Inherits=WhiteSur$variant
        Directories=places/scalable

        [places/scalable]
        Size=64
        Context=Places
        MinSize=32
        MaxSize=512
        Type=Scalable
        EOF
          done
        done
      '';
  # System Settings > Appearance's applier (programs.orchard.appearance).
  themeCmd = shellLib.themeCmd {
    inherit pkgs gtk4Theme;
    hyprctl = "${osConfig.programs.hyprland.package}/bin/hyprctl";
  };
  # The idle listeners (programs.orchard.idle) and Night Shift, shared by the
  # baked config and the wrappers that render it again from the shell's
  # settings (lib/serviceCmd.nix).
  idleListeners =
    let
      # Hyprland 0.57 (Lua): hl.dsp.dpms({ action = "on" | "off" }).
      # A display turned off this way does not wake on input by itself
      # (misc.key_press_enables_dpms is off), so on-resume turns it back on.
      dpms = state: "hyprctl eval 'hl.dispatch(hl.dsp.dpms({ action = \"${state}\" }))'";
      # Save the level and dim to 10%, but never brighten a display that is
      # already below it.
      dim = "brightnessctl -s >/dev/null; [ \"$(brightnessctl -m | cut -d, -f4 | tr -d %)\" -gt 10 ] && brightnessctl -q set 10%";
      # Tell the shell first, so automatic brightness pauses rather than
      # learning the dim as a preference. A missing shell must not stop the
      # dim, hence the `;`.
      idleIpc = state: "${sysCfg.quickshellPackage}/bin/qs ipc call brightness setIdle ${state} >/dev/null 2>&1";
    in
    {
      dim = {
        on-timeout = "${idleIpc "true"}; ${dim}";
        on-resume = "brightnessctl -q -r; ${idleIpc "false"}";
      };
      lock.on-timeout = "loginctl lock-session";
      off = {
        on-timeout = dpms "off";
        on-resume = dpms "on";
      };
    };
  hypridleGeneral = {
    # Deliberately no --no-duplicate: if lock.qml ever failed to load,
    # Quickshell would keep running with no window and no lock, and
    # --no-duplicate would then turn every later lock request into an
    # "already running" exit 0 (lid closes unlocked). So a lock
    # request while locked starts a second instance, and Hyprland
    # (misc.allow_session_lock_restore) lets it replace the held
    # lock without telling the old client. lock.qml therefore kills
    # every other lock.qml once it is secure, and quits itself if
    # it is not secure within 15 s (request ignored). The
    # wrapper (lib/lockCmd.nix) starts it again if it crashes.
    lock_cmd = "${
      shellLib.lockCmd {
        inherit pkgs;
        quickshell = "${sysCfg.quickshellPackage}/bin/quickshell";
        lockQml = "${config.xdg.configHome}/quickshell/lock.qml";
      }
    }";
    # 3 = hold sleep until the compositor reports the session
    # locked (hypridle 0.1.8, src/core/Hypridle.cpp: "case 3: wait
    # until locked", via hyprland-lock-notify-v1). The default 2
    # only waits when the commands mention hyprlock.
    inhibit_sleep = 3;
    before_sleep_cmd = "loginctl lock-session";
  };
  # Seconds, 0 for never.
  secs = v: if v == null then 0 else v;
  idleDefault = "${toString (secs cfg.idle.dimAfter)} ${toString (secs cfg.idle.lockAfter)} ${toString (secs cfg.idle.displayOffAfter)}";
  nightSchedule = cfg.nightShift.schedule;
  nightDefault = "${toString cfg.nightShift.temperature} ${
    if nightSchedule == null then "- -" else "${nightSchedule.from} ${nightSchedule.to}"
  }";
  serviceCmds = shellLib.serviceCmd {
    inherit
      lib
      pkgs
      idleDefault
      nightDefault
      ;
    hypridle = config.services.hypridle.package;
    hyprsunset = config.services.hyprsunset.package;
    hyprctl = "${osConfig.programs.hyprland.package}/bin/hyprctl";
    idle = {
      general = hypridleGeneral;
    }
    // idleListeners;
  };
  # Ghostty takes orchard-theme's font only while its own is Orchard's, so
  # a font set in programs.ghostty.settings stays.
  ghosttyFontIsOrchards =
    lib.toList (config.programs.ghostty.settings.font-family or [ ])
    == [ cfg.appearance.fonts.monospace ];
in
{
  options.programs.orchard = {
    enable = lib.mkEnableOption "the macOS-like Hyprland + Quickshell session for this user";

    keybindings = lib.mkOption {
      type = lib.types.enum [
        "super"
        "toshy"
        "windows"
      ];
      default = "super";
      description = ''
        `super`: physical Super is Cmd. `toshy`: Toshy rewrites Cmd chords to
        Super+Alt+Ctrl+<key>, and its keymap is spliced into Toshy's config.
        `windows`: Windows-style shortcuts (Alt+Tab, Alt+F4, Win+arrows) for a
        PC keyboard, where Ctrl stays the apps' modifier.
      '';
    };

    terminal = lib.mkOption {
      type = lib.types.str;
      default = "ghostty";
      description = ''
        Terminal command the Hyprland binds launch. Ghostty is installed and
        configured only when this command runs it; install any other
        terminal yourself.
      '';
    };

    idle =
      let
        seconds =
          default: description:
          lib.mkOption {
            type = lib.types.nullOr lib.types.ints.positive;
            inherit default description;
          };
      in
      {
        dimAfter = seconds 270 "Seconds idle before the display dims to 10% (restored on activity), or null for never.";
        lockAfter = seconds 300 "Seconds idle before the screen locks, or null for never. Like macOS's \"Require password immediately\" once the display sleeps.";
        displayOffAfter = seconds 305 "Seconds idle before the display turns off (back on at the next input), or null for never.";
      };

    lockedSettings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "idle.*"
        "appearance.accent"
      ];
      description = ''
        Settings keys (or `prefix.*` patterns) that System Settings cannot
        change: they ignore any override, and their controls are shown
        disabled. The keys are those of `~/.config/orchard/defaults.json`
        (see docs/settings-model.md); a pattern that matches none is ignored.
      '';
    };

    windowBars.enable = lib.mkEnableOption ''
      title bars on windows that draw none (X11 apps, Horizon...), from the
      hyprbars plugin: minimise / maximise / close buttons on the side
      `appearance.buttons` names, drag the bar to move the window, double-click
      to maximise. Wayland apps are left to their own header bars. Add
      `["hyprbars:no_bar"] = true` to a window_rule in `hyprland.extraConfig`
      to exclude a window
    '';

    hyprland.extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Lua appended to the generated hyprland.lua.";
    };

    wallpaper = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      # `or null`: without the NixOS module the friendly assertion below
      # must still be reachable.
      default = osConfig.programs.orchard.wallpaper or null;
      defaultText = lib.literalExpression "osConfig.programs.orchard.wallpaper";
      description = ''
        Wallpaper file. When null, the Bing picture of the day is fetched.
        Use a Nix path literal (copied to the store) or a world-readable
        file; the login screen runs as greetd's `greeter` user and cannot
        read your home directory.
      '';
    };

    appearance = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "macOS look for apps: WhiteSur GTK/Qt/icons, Apple cursor, Ghostty, fonts.";
      };
      # The options below but the font packages are defaults System
      # Settings > Appearance can override (docs/settings-model.md).
      mode = lib.mkOption {
        type = lib.types.enum [
          "light"
          "dark"
          "auto"
        ];
        default = "dark";
        description = "Light or dark for the shell and apps (WhiteSur GTK, Qt and icons; Ghostty's colours); auto switches at `auto.light` and `auto.dark`.";
      };
      auto = {
        light = lib.mkOption {
          type = lib.types.strMatching "([01][0-9]|2[0-3]):[0-5][0-9]";
          default = "07:00";
          description = "Local time (HH:MM) auto mode turns light.";
        };
        dark = lib.mkOption {
          type = lib.types.strMatching "([01][0-9]|2[0-3]):[0-5][0-9]";
          default = "19:00";
          description = "Local time (HH:MM) auto mode turns dark.";
        };
      };
      accent = lib.mkOption {
        type = lib.types.enum [
          "blue"
          "purple"
          "pink"
          "red"
          "orange"
          "yellow"
          "green"
          "graphite"
        ];
        default = "blue";
        description = "Accent colour of the shell and of GTK apps' WhiteSur theme.";
      };
      cursor = {
        style = lib.mkOption {
          type = lib.types.enum [
            "black"
            "white"
          ];
          default = "black";
          description = "Apple cursor colour: black (macOS) or white.";
        };
        size = lib.mkOption {
          type = lib.types.ints.between 16 64;
          default = 24;
          description = "Cursor size in pixels.";
        };
      };
      buttons = lib.mkOption {
        type = lib.types.enum [
          "left"
          "right"
        ];
        default = "left";
        description = "Side of the window title bar the close, minimise and maximise buttons sit on (GTK apps).";
      };
      fonts = {
        size = lib.mkOption {
          type = lib.types.ints.between 8 20;
          default = 11;
          description = "UI and monospace font size in points.";
        };
        sans = lib.mkOption {
          type = lib.types.str;
          default = "Inter";
          description = "UI font family name.";
        };
        sansPackage = lib.mkOption {
          type = lib.types.package;
          default = pkgs.inter;
          defaultText = lib.literalExpression "pkgs.inter";
          description = "Package providing the UI font.";
        };
        monospace = lib.mkOption {
          type = lib.types.str;
          default = "JetBrainsMono NFM";
          description = "Monospace font family name.";
        };
        monospacePackage = lib.mkOption {
          type = lib.types.package;
          default = pkgs.nerd-fonts.jetbrains-mono;
          defaultText = lib.literalExpression "pkgs.nerd-fonts.jetbrains-mono";
          description = "Package providing the monospace font.";
        };
      };
    };

    firefox.profiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ ".config/mozilla/firefox/abc123.default" ];
      description = "Firefox profile directories (relative to home) that get the WhiteSur theme.";
    };

    nightShift = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Night Shift: run hyprsunset and show its button in Control Centre.";
      };
      temperature = lib.mkOption {
        type = lib.types.ints.between 1000 6500;
        default = 4000;
        description = "Colour temperature (kelvin) while Night Shift is on; lower is warmer.";
      };
      schedule = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.submodule {
            options =
              let
                hhmm =
                  description:
                  lib.mkOption {
                    type = lib.types.strMatching "([01][0-9]|2[0-3]):[0-5][0-9]";
                    inherit description;
                  };
              in
              {
                from = hhmm "Local time (HH:MM) Night Shift turns on.";
                to = hhmm "Local time (HH:MM) Night Shift turns off.";
              };
          }
        );
        default = null;
        example = {
          from = "22:00";
          to = "07:00";
        };
        description = "Turn Night Shift on and off at fixed times. Without it, Night Shift is only switched from Control Centre.";
      };
    };

    notifications = {
      banners = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Show banners for new notifications. Off still keeps them in Notification Centre; critical ones always show.";
      };
      bannerSeconds = lib.mkOption {
        type = lib.types.ints.between 2 30;
        default = 5;
        description = "How long a banner stays, unless the app asks for less. Critical ones stay until dismissed.";
      };
      muted = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "firefox" ];
        description = "Apps whose banners are off, by desktop entry (or the name they send). Their notifications still reach Notification Centre.";
      };
    };

    focus.schedule = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options =
            let
              hhmm =
                description:
                lib.mkOption {
                  type = lib.types.strMatching "([01][0-9]|2[0-3]):[0-5][0-9]";
                  inherit description;
                };
            in
            {
              from = hhmm "Local time (HH:MM) Focus turns on.";
              to = hhmm "Local time (HH:MM) Focus turns off.";
            };
        }
      );
      default = null;
      example = {
        from = "22:00";
        to = "07:00";
      };
      description = "Turn Focus (Do Not Disturb) on at fixed times. Without it, Focus is only switched from Control Centre.";
    };

    # Settings System Settings can change (docs/settings-model.md). These
    # become ~/.config/orchard/defaults.json; System Settings' changes
    # override them until the value here changes. The defaults mirror
    # shell/qml/lib/prefs.js (checked by prefs-defaults).
    display.autoBrightness = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Automatic brightness from the ambient light sensor (System Settings > Displays).";
    };
    keyboard.autoBacklight = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Light the keyboard in low light (System Settings > Displays).";
    };
    keyboard.repeatRate = lib.mkOption {
      type = lib.types.ints.between 5 60;
      default = 25;
      description = "Key repeat rate, in repeats per second (System Settings > Keyboard).";
    };
    keyboard.repeatDelay = lib.mkOption {
      type = lib.types.ints.between 150 1500;
      default = 600;
      description = "Delay before a held key repeats, in milliseconds (System Settings > Keyboard).";
    };
    pointer.speed = lib.mkOption {
      type = lib.types.numbers.between (-1) 1;
      default = 0;
      description = "Tracking speed of trackpads and mice, from -1 (slowest) to 1 (System Settings > Trackpad).";
    };
    trackpad = {
      tapToClick = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Tap the trackpad to click.";
      };
      naturalScroll = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Trackpad content follows the fingers, as on macOS.";
      };
    };
    mouse.naturalScroll = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Natural scrolling for mouse wheels.";
    };
    clock = {
      hour24 = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "The menu-bar clock in 24-hour time (System Settings > Date & Time).";
      };
      showWeekday = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "The day of the week in the menu-bar clock.";
      };
      showDate = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "The month and day in the menu-bar clock.";
      };
      showSeconds = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Seconds in the menu-bar clock.";
      };
    };
    hotCorners =
      let
        actionType = lib.types.enum [
          "none"
          "missioncontrol"
          "notifications"
          "spotlight"
          "screenshot"
          "lock"
        ];
      in
      {
        topLeft = lib.mkOption {
          type = actionType;
          default = "none";
          description = "What the top left screen corner does.";
        };
        topRight = lib.mkOption {
          type = actionType;
          default = "none";
          description = "What the top right screen corner does.";
        };
        bottomLeft = lib.mkOption {
          type = actionType;
          default = "none";
          description = "What the bottom left screen corner does.";
        };
        bottomRight = lib.mkOption {
          type = actionType;
          default = "none";
          description = "What the bottom right screen corner does.";
        };
      };
    clipboard.history = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Keep a history of what is copied (text and images) for Spotlight's \"clip\" search. It records everything copied, passwords included.";
    };
    screenshot = {
      location = lib.mkOption {
        type = lib.types.enum [
          "pictures"
          "desktop"
          "documents"
          "clipboard"
        ];
        default = "pictures";
        description = "Where screenshots go: ~/Pictures/Screenshots, the Desktop, Documents, or only the clipboard. Screen recordings use the same folder (Videos when this is the clipboard).";
      };
      delay = lib.mkOption {
        type = lib.types.ints.between 0 30;
        default = 0;
        description = "Seconds to wait before a screenshot or recording starts, after the selection.";
      };
      pointer = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Include the mouse pointer in screenshots.";
      };
    };
    region.firstWeekday = lib.mkOption {
      type = lib.types.enum [
        "auto"
        "sunday"
        "monday"
        "saturday"
      ];
      default = "auto";
      description = "First day of the week in Notification Centre's calendar; auto follows the system locale (System Settings > Language & Region).";
    };
    dock = {
      pins = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "org.gnome.Nautilus"
          "firefox"
          "com.mitchellh.ghostty"
          "codium"
          "vesktop"
          "claude-desktop"
          "thunderbird"
        ];
        description = "Desktop entry ids (without .desktop) pinned to the Dock, left to right.";
      };
      magnify = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Magnify Dock icons under the pointer.";
      };
      autohide = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Hide the Dock until the pointer reaches the bottom edge.";
      };
      iconSize = lib.mkOption {
        type = lib.types.ints.between 32 80;
        default = 48;
        description = "Dock icon size in logical pixels.";
      };
    };

    apps.enable = lib.mkEnableOption ''
      Orchard's app set: GNOME's image viewer (Loupe), PDF viewer (Papers),
      Text Editor, Calculator, system monitor (Resources), Disks and archive
      manager (File Roller), made the defaults for their file types along
      with Nautilus. home-manager then manages ~/.config/mimeapps.list
    '';

    localsearch.directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "&DOCUMENTS"
        "&DOWNLOAD"
        "&DESKTOP"
        "&PICTURES"
        "&MUSIC"
        "&VIDEOS"
      ];
      description = "Directories LocalSearch indexes recursively, for Spotlight file results.";
    };

    appStore.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        An App Store for this user: installs Bazaar, a GTK 4 Flathub store,
        shown as "App Store" with the Mac App Store icon when the macOS look
        is on. Needs the NixOS module's programs.orchard.appStore.enable,
        which sets up Flatpak and Flathub for the machine.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = osEnabled;
            message = "programs.orchard (home-manager) needs the NixOS module: set programs.orchard.enable and .user in your NixOS config";
          }
          {
            assertion = !cfg.appStore.enable || (osConfig.programs.orchard.appStore.enable or false);
            message = "programs.orchard.appStore.enable (home-manager) needs Flatpak: set programs.orchard.appStore.enable in your NixOS config";
          }
        ];
      }

      # Everything below reads osConfig.programs.orchard, which does not
      # exist without the NixOS module; the assertion above reports that.
      (lib.mkIf osEnabled (
        lib.mkMerge [
          {
            # State (dock pins, focus, notification history) used to live in
            # ~/.local/state/macos-shell. Move it once. `run` honours dry-run;
            # never `exit` here: it would abort the whole activation.
            home.activation.orchardStateMigrate = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
              old="$HOME/.local/state/macos-shell"
              new="$HOME/.local/state/orchard"
              if [ -d "$old" ] && [ ! -e "$new" ]; then
                run mv "$old" "$new"
              fi
            '';

            # gpg-agent from home-manager: the Orchard PIN dialog too (see
            # the NixOS option programs.orchard.pinentry.enable).
            services.gpg-agent.pinentry.package = lib.mkIf (sysCfg.pinentry.enable or false) (
              lib.mkOverride 900 sysCfg.pinentry.package
            );

            xdg.configFile."hypr/hyprland.lua".text = shellLib.render.renderHyprland {
              inherit (sysCfg) monitors;
              inherit (cfg) keybindings terminal;
              xkb = { inherit (osConfig.services.xserver.xkb) layout variant options; };
              cursor =
                if cfg.appearance.enable then { inherit (config.home.pointerCursor) name size; } else null;
              input = {
                repeat_rate = cfg.keyboard.repeatRate;
                repeat_delay = cfg.keyboard.repeatDelay;
                sensitivity = cfg.pointer.speed;
                natural_scroll = cfg.mouse.naturalScroll;
                touchpad_natural_scroll = cfg.trackpad.naturalScroll;
                tap_to_click = cfg.trackpad.tapToClick;
              };
              titleBars =
                if cfg.windowBars.enable then
                  {
                    plugin = "${pkgs.hyprlandPlugins.hyprbars}/lib/libhyprbars.so";
                    alignment = cfg.appearance.buttons;
                  }
                else
                  null;
              extraConfig = cfg.hyprland.extraConfig;
            };
            xdg.configFile."quickshell" = {
              source = shellConfig;
              recursive = true;
            };
            # The shell's System Settings window: Spotlight and the Dock find
            # it through this entry (the Dock maps the org.quickshell window
            # class to it, see lib/dock.js).
            xdg.desktopEntries.orchard-settings = {
              name = "System Settings";
              genericName = "Settings";
              comment = "Wi-Fi, Bluetooth, Sound, Displays, Battery, Desktop & Dock";
              exec = "qs ipc call settings open last";
              icon = "preferences-system";
              categories = [ "Settings" ];
              terminal = false;
            };

            # Bazaar as "App Store", with WhiteSur's Mac App Store icon when
            # the macOS look is on. Same id as Bazaar's own entry, so this
            # one replaces it and the Dock maps its window here.
            home.packages = lib.mkIf cfg.appStore.enable [ pkgs.bazaar ];
            xdg.desktopEntries."io.github.kolunmi.Bazaar" = lib.mkIf cfg.appStore.enable {
              name = "App Store";
              genericName = "App Store";
              comment = "Find, install and update Flatpak apps from Flathub";
              exec = "bazaar-daemon %U";
              icon = if cfg.appearance.enable then "Appstore" else "io.github.kolunmi.Bazaar";
              categories = [ "GTK" "Utility" ];
              settings.Keywords = "Software;Flatpak;Flathub;Install;Apps;Store;";
              mimeType = [
                "x-scheme-handler/appstream"
                "x-scheme-handler/flatpak"
                "x-scheme-handler/flatpak+https"
                "application/vnd.flatpak"
                "application/vnd.flatpak.ref"
                "application/x-freedesktop-appstream-component"
              ];
              startupNotify = true;
              terminal = false;
            };

            systemd.user.services.quickshell = {
              Unit = {
                Description = "Quickshell (macOS-like shell)";
                PartOf = [ "graphical-session.target" ];
                After = [ "graphical-session.target" ];
                # Quickshell doesn't notice the config symlinks being swapped
                # by a switch, so restart it whenever the QML changes.
                X-Restart-Triggers = [ "${shellConfig}" ];
              };
              Service = {
                ExecStart = "${sysCfg.quickshellPackage}/bin/quickshell -p ${config.xdg.configHome}/quickshell";
                Restart = "on-failure";
                # Dock-launched apps share this cgroup; don't kill them with the shell.
                KillMode = "process";
                Environment =
                  [ "ORCHARD_SERVICES=${lib.getExe' serviceCmds.services "orchard-services"}" ]
                  ++ lib.optionals cfg.appearance.enable (
                    [
                      "QS_ICON_THEME=WhiteSur-dark"
                      "ORCHARD_THEME=${lib.getExe themeCmd}"
                    ]
                    ++ lib.optional ghosttyFontIsOrchards "ORCHARD_GHOSTTY_FONT=1"
                  )
                  ++ wallpaperEnv;
              };
              Install.WantedBy = [ "graphical-session.target" ];
            };

            # ~/.face as the login screen's picture: AccountsService copies it
            # (as this user, so only what the user can read) to
            # /var/lib/AccountsService/icons/<user>, which the greeter reads.
            # At login, and again whenever ~/.face changes.
            systemd.user.services.orchard-face = lib.mkIf (osConfig.services.accounts-daemon.enable or false) {
              Unit = {
                Description = "Share ~/.face with the login screen";
                After = [ "graphical-session.target" ];
              };
              Service = {
                Type = "oneshot";
                ExecStart = lib.getExe (
                  pkgs.writeShellApplication {
                    name = "orchard-face";
                    runtimeInputs = [
                      pkgs.coreutils
                      pkgs.systemd
                    ];
                    text = ''
                      face="$HOME/.face"
                      [ -e "$face" ] || exit 0
                      busctl --system call org.freedesktop.Accounts \
                        "/org/freedesktop/Accounts/User$(id -u)" \
                        org.freedesktop.Accounts.User SetIconFile s "$(readlink -f "$face")"
                    '';
                  }
                );
              };
              Install.WantedBy = [ "graphical-session.target" ];
            };
            systemd.user.paths.orchard-face = lib.mkIf (osConfig.services.accounts-daemon.enable or false) {
              Unit.Description = "Watch ~/.face for the login screen";
              Path.PathChanged = "%h/.face";
              Install.WantedBy = [ "graphical-session.target" ];
            };

            # Lock before suspend, and dim / lock / display off when idle
            # (programs.orchard.idle). Apps holding an idle inhibitor (video
            # playback, presentations) postpone all three.
            services.hypridle = {
              enable = true;
              # What hypridle runs until the shell has written its own
              # timers; orchard-hypridle renders them (lib/serviceCmd.nix).
              settings = {
                general = hypridleGeneral;
                listener =
                  let
                    at = timeout: attrs: lib.optional (timeout != null) ({ inherit timeout; } // attrs);
                  in
                  at cfg.idle.dimAfter idleListeners.dim
                  ++ at cfg.idle.lockAfter idleListeners.lock
                  ++ at cfg.idle.displayOffAfter idleListeners.off;
              };
            };
            systemd.user.services.hypridle.Service.ExecStart = lib.mkForce "${serviceCmds.hypridle}";

            fonts.fontconfig.enable = true;

            # Ghostty draws its own title bar here (Hyprland draws none).
            programs.ghostty = lib.mkIf ghosttyTerminal {
              enable = true;
              enableZshIntegration = lib.mkDefault true;
              settings = {
                window-decoration = lib.mkDefault "client";
                shell-integration-features = lib.mkDefault "ssh-env,ssh-terminfo";
              };
            };
          }

          # Settings defaults for the shell (services/Preferences.qml).
          {
            xdg.configFile."orchard/defaults.json".text = builtins.toJSON {
              version = 1;
              values = {
                wallpaper = if cfg.wallpaper == null then "" else "${cfg.wallpaper}";
                "display.autoBrightness" = cfg.display.autoBrightness;
                "keyboard.autoBacklight" = cfg.keyboard.autoBacklight;
                "clock.hour24" = cfg.clock.hour24;
                "clock.showWeekday" = cfg.clock.showWeekday;
                "clock.showDate" = cfg.clock.showDate;
                "clock.showSeconds" = cfg.clock.showSeconds;
                "region.firstWeekday" = cfg.region.firstWeekday;
                "clipboard.history" = cfg.clipboard.history;
                "hotcorners.topLeft" = cfg.hotCorners.topLeft;
                "hotcorners.topRight" = cfg.hotCorners.topRight;
                "hotcorners.bottomLeft" = cfg.hotCorners.bottomLeft;
                "hotcorners.bottomRight" = cfg.hotCorners.bottomRight;
                "screenshot.location" = cfg.screenshot.location;
                "screenshot.delay" = cfg.screenshot.delay;
                "screenshot.pointer" = cfg.screenshot.pointer;
                "dock.pins" = cfg.dock.pins;
                "dock.magnify" = cfg.dock.magnify;
                "dock.autohide" = cfg.dock.autohide;
                "dock.iconSize" = cfg.dock.iconSize;
                "keyboard.repeatRate" = cfg.keyboard.repeatRate;
                "keyboard.repeatDelay" = cfg.keyboard.repeatDelay;
                "pointer.speed" = cfg.pointer.speed;
                "trackpad.tapToClick" = cfg.trackpad.tapToClick;
                "trackpad.naturalScroll" = cfg.trackpad.naturalScroll;
                "mouse.naturalScroll" = cfg.mouse.naturalScroll;
                "appearance.mode" = cfg.appearance.mode;
                "appearance.cursor.style" = cfg.appearance.cursor.style;
                "appearance.cursor.size" = cfg.appearance.cursor.size;
                "appearance.fonts.sans" = cfg.appearance.fonts.sans;
                "appearance.fonts.monospace" = cfg.appearance.fonts.monospace;
                "appearance.fonts.size" = cfg.appearance.fonts.size;
                "appearance.buttons" = cfg.appearance.buttons;
                "appearance.auto.light" = cfg.appearance.auto.light;
                "appearance.auto.dark" = cfg.appearance.auto.dark;
                "appearance.accent" = cfg.appearance.accent;
                "idle.dimAfter" = secs cfg.idle.dimAfter;
                "idle.lockAfter" = secs cfg.idle.lockAfter;
                "idle.displayOffAfter" = secs cfg.idle.displayOffAfter;
                "nightShift.temperature" = cfg.nightShift.temperature;
                "nightShift.schedule" = nightSchedule != null;
                "nightShift.from" = if nightSchedule == null then "22:00" else nightSchedule.from;
                "nightShift.to" = if nightSchedule == null then "07:00" else nightSchedule.to;
                "notifications.banners" = cfg.notifications.banners;
                "notifications.bannerSeconds" = cfg.notifications.bannerSeconds;
                "notifications.muted" = cfg.notifications.muted;
                "focus.schedule" = cfg.focus.schedule != null;
                "focus.from" = if cfg.focus.schedule == null then "22:00" else cfg.focus.schedule.from;
                "focus.to" = if cfg.focus.schedule == null then "07:00" else cfg.focus.schedule.to;
              };
              locked = cfg.lockedSettings;
            };
          }

          # Night Shift: hyprsunset tints the outputs; Control Centre's button
          # runs orchard-nightshift. A schedule is hyprsunset's own profiles,
          # and the button overrides it until the next switch time.
          (lib.mkIf cfg.nightShift.enable (
            {
              services.hyprsunset = {
                enable = true;
                # hyprsunset starts at 6000 K without a profile; start untinted
                # (with a schedule, the current profile applies instead).
                extraArgs = lib.optional (cfg.nightShift.schedule == null) "--identity";
                settings.profile = lib.optionals (cfg.nightShift.schedule != null) [
                  {
                    time = cfg.nightShift.schedule.to;
                    identity = true;
                  }
                  {
                    time = cfg.nightShift.schedule.from;
                    inherit (cfg.nightShift) temperature;
                  }
                ];
              };
              # The shell's own schedule and temperature (System Settings) are
              # rendered at start by orchard-hyprsunset (lib/serviceCmd.nix).
              systemd.user.services.hyprsunset.Service.ExecStart = lib.mkForce "${serviceCmds.hyprsunset}";
              home.packages = [ serviceCmds.nightshift ];
            }
          ))

          # The opt-in app set. Without it Orchard sets no file associations.
          # The order decides ties: Nautilus first (folders, and archives it
          # extracts in place, as macOS's Archive Utility does), Disks before
          # File Roller so disk images mount (both claim them), File Roller
          # for the archive types Nautilus doesn't take.
          (lib.mkIf cfg.apps.enable {
            home.packages = with pkgs; [
              loupe
              papers
              gnome-text-editor
              gnome-calculator
              resources
              gnome-disk-utility
              file-roller
            ];
            xdg.mimeApps = {
              enable = true;
              defaultApplicationPackages = with pkgs; [
                nautilus
                loupe
                papers
                gnome-text-editor
                gnome-disk-utility
                file-roller
              ];
            };
          })

          # The lock screen is its own quickshell process, started by hypridle,
          # so the wallpaper variable must reach hypridle too.
          (lib.mkIf (cfg.wallpaper != null) {
            systemd.user.services.hypridle.Service.Environment = wallpaperEnv;
          })

          (lib.mkIf cfg.appearance.enable (
            {
              # Ghostty's built-in macOS Terminal colours, light or dark with
              # the app theme (it follows the portal's colour scheme).
              programs.ghostty.settings = {
                theme = lib.mkDefault "light:Apple System Colors Light,dark:Apple System Colors";
                font-family = lib.mkDefault cfg.appearance.fonts.monospace;
                # orchard-theme's font; an empty file unless the font above
                # is Orchard's (ORCHARD_GHOSTTY_FONT).
                config-file = lib.mkDefault "?${config.xdg.configHome}/ghostty/orchard-font";
              };

              home.packages = [
                cfg.appearance.fonts.sansPackage
                cfg.appearance.fonts.monospacePackage
                # Both variants of each, for System Settings > Appearance.
                gtkTheme
                pkgs.whitesur-icon-theme
                iconAccents
              ];

              # macOS look for apps: WhiteSur for GTK 3/4 and Qt (Kvantum),
              # WhiteSur icons, the Apple cursor, buttons on the left. The
              # shell's orchard-theme (lib/themeCmd.nix) applies them, with
              # System Settings' overrides, at every start, so home-manager
              # writes none of the dconf keys and files it owns: an
              # activation would put the Nix values back over the user's.
              # Stylix and the like lose them too.
              home.pointerCursor = {
                # Other modules may disable it (e.g. on a desktop-less host).
                enable = lib.mkForce true;
                name = if cfg.appearance.cursor.style == "white" then "macOS-White" else "macOS";
                package = pkgs.apple-cursor;
                inherit (cfg.appearance.cursor) size;
                gtk.enable = lib.mkForce false;
                x11.enable = true;
              };
              gtk = {
                theme = lib.mkForce null;
                iconTheme = lib.mkForce null;
                font = lib.mkForce null;
                cursorTheme = lib.mkForce null;
                colorScheme = lib.mkForce null;
                gtk4.theme = lib.mkForce null;
              };
              xdg.configFile =
                lib.genAttrs
                  [
                    "gtk-4.0/gtk.css"
                    "Kvantum/kvantum.kvconfig"
                    "qt5ct/qt5ct.conf"
                    "qt6ct/qt6ct.conf"
                    "ghostty/orchard-font"
                  ]
                  (_: {
                    enable = lib.mkForce false;
                  })
                // {
                  "Kvantum/WhiteSur".source = "${pkgs.whitesur-kde}/share/Kvantum/WhiteSur";
                };
              qt = {
                enable = true;
                platformTheme.name = "qtct";
                style.name = "kvantum";
              };

              # WhiteSur Firefox theme. Only the two prefs the theme needs:
              # user.js prefs persist in prefs.js after the session is switched
              # off, and these two are inert elsewhere.
              home.file = lib.mkMerge (
                map (p: {
                  "${p}/chrome".source = import ../shell/firefox.nix { inherit pkgs; };
                  "${p}/user.js".text = ''
                    user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
                    user_pref("svg.context-properties.content.enabled", true);
                  '';
                }) cfg.firefox.profiles
              );
            }
            # Ghostty gets Stylix's colours and 0.85 opacity if Stylix is on;
            # turn that off so Ghostty keeps its macOS Terminal look. Its
            # GTK, GNOME, Qt and KDE targets would write what orchard-theme
            # owns.
            // lib.optionalAttrs (options ? stylix) {
              stylix.targets = {
                ghostty.enable = false;
              }
              //
                lib.genAttrs
                  (lib.filter (t: options.stylix.targets ? ${t}) [
                    "gtk"
                    "gnome"
                    "qt"
                    "kde"
                  ])
                  (_: {
                    enable = lib.mkForce false;
                  });
            }
          ))

          # The shell's pairing agent (orchard-bt-agent) is the default BlueZ
          # agent; blueman-applet's AuthAgent would race it for that at login.
          (lib.mkIf sysCfg.bluetooth.pairingAgent {
            dconf.settings."org/blueman/general".plugin-list = lib.mkDefault [ "!AuthAgent" ];
          })

          # LocalSearch scope for Spotlight file results. metadata.db marks
          # a Calibre library, so its book files are skipped.
          (lib.mkIf sysCfg.localsearch.enable {
            dconf.settings."org/freedesktop/tracker/miner/files" = {
              index-recursive-directories = cfg.localsearch.directories;
              index-single-directories = [ ];
              ignored-directories = [
                ".cache"
                ".git"
                "node_modules"
                "result"
                "po"
                "CVS"
                "core-dumps"
                "lost+found"
              ];
              ignored-directories-with-content = [
                ".nomedia"
                ".trackerignore"
                "metadata.db"
              ];
              throttle = 20;
              low-disk-space-limit = 5;
            };
          })

          # Toshy's config is a mutable user file written by its own
          # installer, so splice our keymap into its `user_apps` slice
          # (preserved across Toshy upgrades) between our own markers.
          # Idempotent; skipped silently if Toshy's config isn't there yet.
          # The keymap is gated on DESKTOP_ENV == 'hyprland', so it stays
          # inert under other desktops. `run` honours home-manager dry-run. Must never `exit` (activation snippet).
          (lib.mkIf (cfg.keybindings == "toshy") {
            home.activation.toshyHyprlandChords = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
              run ${pkgs.python3}/bin/python3 ${../shell/toshy/splice.py} \
                "${config.xdg.configHome}/toshy/toshy_config.py" \
                ${../shell/toshy/hyprland-slice.py} || true
            '';
          })
        ]
      ))
    ]
  );
}
