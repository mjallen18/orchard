{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.orchard;
  # Services Orchard turns on for a desktop (keyring, removable media, power
  # profiles, printing). One step weaker than mkDefault: a host that sets
  # its own mkDefault (e.g. `avahi.enable = mkDefault false`) wins instead
  # of failing evaluation with conflicting definitions.
  serviceDefault = lib.mkOverride 1100;
  shellLib = import ../lib { inherit lib; };
  # The accounts the login screen offers, `user` first.
  loginUsers = [
    {
      name = cfg.user;
      inherit (cfg) displayName;
    }
  ]
  ++ map (u: { inherit (u) name displayName; }) cfg.extraUsers;
  # Enabled Nebula networks, for System Settings > VPN: the shell shows and
  # toggles nebula@<name>.service and reads the tun device's address.
  nebulaNetworks = lib.mapAttrsToList (name: net: {
    inherit name;
    device = if net.tun.disable then "" else net.tun.device;
  }) (lib.filterAttrs (_: net: net.enable) (config.services.nebula.networks or { }));
  inherit (shellLib) render icons mkShellConfig;
  shellConfig = mkShellConfig {
    inherit pkgs;
    machine = {
      loginUser = cfg.user;
      inherit (cfg) displayName notch wallpaper;
      users = loginUsers;
      inherit nebulaNetworks;
      caffeineApps = cfg.caffeine.apps;
      polkitAgent = cfg.polkitAgent.enable;
    };
    icons = icons.resolveIcons {
      inherit pkgs;
      package = cfg.statusIcons.package;
      name = cfg.statusIcons.name;
      overrides = cfg.statusIcons.overrides;
      logo = cfg.logo;
    };
  };
in
{
  options.programs.orchard = {
    enable = lib.mkEnableOption "the macOS-like Hyprland + Quickshell session (greetd, UWSM, Quickshell shell)";

    user = lib.mkOption {
      type = lib.types.str;
      description = "Login user the greeter and lock screen are for.";
    };

    displayName = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Name shown on the greeter and lock screen.";
    };

    extraUsers = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            name = lib.mkOption {
              type = lib.types.str;
              description = "Account name.";
            };
            displayName = lib.mkOption {
              type = lib.types.str;
              default = "";
              description = "Name shown under the account on the login screen.";
            };
          };
        }
      );
      default = [ ];
      example = [
        {
          name = "alice";
          displayName = "Alice";
        }
      ];
      description = ''
        More accounts the login screen offers besides `user`. With any, it
        opens on a row of accounts, like the macOS login window: pick one,
        then type its password. Each needs its own home-manager
        programs.orchard for the Orchard desktop.
      '';
    };

    vpn.nebula.withoutPassword = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Let `user`, in the active local session, start, stop and restart the
        units of the configured services.nebula.networks (and nothing else)
        without a password, so System Settings > VPN connects like macOS.
        When false, each toggle asks for an administrator password.
      '';
    };

    monitors = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      default = render.defaultMonitors;
      description = "Monitor rules for the session's and the greeter's Hyprland configs.";
    };

    caffeine.apps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "mpv"
        "steam"
      ];
      description = ''
        Window classes (as `hyprctl clients` shows them, matched
        case-insensitively) that keep the screen from dimming, locking or
        sleeping while one of their windows is open. The Caffeine switch in
        Control Centre does the same by hand.
      '';
    };

    notch = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            output = lib.mkOption {
              type = lib.types.str;
              description = "Output with the notch.";
            };
            left = lib.mkOption {
              type = lib.types.int;
              description = "x-coordinate where the notch starts, in logical px from the output's left edge.";
            };
            right = lib.mkOption {
              type = lib.types.int;
              description = "x-coordinate where the notch ends, in logical px from the output's left edge.";
            };
          };
        }
      );
      default = null;
      description = "Notch geometry for the menu bar, or null for none.";
    };

    wallpaper = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        A local image for the login screen, and the default for the
        home-manager `wallpaper`. When set, nothing is fetched from Bing.
        Use a Nix path literal (`./wall.jpg`, copied to the store) or a
        world-readable file: the login screen runs as greetd's `greeter`
        user, which cannot read files in your home directory.
      '';
    };

    lock.fingerprint = lib.mkOption {
      type = lib.types.bool;
      default = config.services.fprintd.enable;
      defaultText = lib.literalExpression "config.services.fprintd.enable";
      description = ''
        Let a fingerprint unlock the lock screen as well as the password. It
        runs as a second PAM conversation (`orchard-lock-fingerprint`, only
        pam_fprintd), so typing a password never waits for a finger. A
        distribution that turns fingerprint authentication off for services
        by default (Aurora does) needs nothing else: this service is defined
        here, not by `security.pam.services.<name>.fprintAuth`.
      '';
    };

    greeter.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run the Quickshell login screen under greetd.";
    };

    bluetooth.pairingAgent = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Install orchard-bt-agent, the BlueZ pairing agent the shell runs, so
        devices that need a PIN or passkey pair from System Settings >
        Bluetooth (with a sheet to confirm, enter or show the code). It
        registers as the default agent for the session user, and the
        home-manager module turns off blueman-applet's own agent
        (AuthAgent) so the two don't race for that at login.
      '';
    };

    polkitAgent.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Make the shell the session's polkit agent: an app that needs an
        administrator (the App Store installing, GNOME Disks, run0) asks in
        an Orchard sheet. It runs the `polkit-1` PAM stack, so where that
        tries Touch ID, a security key or a fingerprint first, the sheet
        waits for it before asking for the password. Off: hyprpolkitagent
        runs instead, as before.
      '';
    };

    pinentry = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Show PIN and passphrase prompts (a YubiKey's PIN for gpg-agent or
          yubikey-agent, an OpenPGP key's passphrase) as an Orchard dialog.
          This makes orchard-pinentry the default
          `programs.gnupg.agent.pinentryPackage` (yubikey-agent uses that
          too) and, with the home-manager module, the default
          `services.gpg-agent.pinentry.package`. Either one set explicitly
          elsewhere wins. Outside the Orchard session (a TTY, another
          desktop) the prompt goes to `pinentry.fallback` instead.
        '';
      };
      fallback = lib.mkOption {
        type = lib.types.package;
        default = pkgs.pinentry-gnome3;
        defaultText = lib.literalExpression "pkgs.pinentry-gnome3";
        description = ''
          The pinentry used when the Orchard shell isn't running.
          pinentry-gnome3 itself falls back to a terminal prompt.
        '';
      };
      package = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        default = shellLib.pinentry {
          inherit pkgs;
          inherit (cfg.pinentry) fallback;
        };
        defaultText = lib.literalMD "orchard-pinentry, built with `pinentry.fallback`";
        description = "The orchard-pinentry package (for other gpg-agent setups).";
      };
    };

    localsearch.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Spotlight/Nautilus file index (localsearch), started at login.";
    };

    appStore.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Flatpak for an App Store: enables Flatpak with the Flathub remote
        (added system-wide at boot) and Bazaar's D-Bus services. Each user
        who wants the App Store (Bazaar, shown as "App Store" with the Mac
        App Store icon) sets home-manager's programs.orchard.appStore.enable;
        nobody else sees it. Installing system-wide asks for an
        administrator password through the polkit agent.
      '';
    };

    hyprlandMinimizePatch = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Patch Hyprland so an app's own minimize request (e.g. a title-bar
        minimize button) is reported as the `window.minimize` event; stock
        Hyprland drops it, and the generated config parks the window on it.
        Hyprland is then built locally instead of coming from the binary
        cache. Applies to the default `programs.hyprland.package` only: a
        package set elsewhere is used as given.
      '';
    };

    quickshellPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.quickshell;
      defaultText = lib.literalExpression "pkgs.quickshell";
      description = "Quickshell package (>= 0.3).";
    };

    statusIcons = {
      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.adwaita-icon-theme;
        defaultText = lib.literalExpression "pkgs.adwaita-icon-theme";
        description = "Icon theme package the status icons are resolved from.";
      };
      name = lib.mkOption {
        type = lib.types.str;
        default = "Adwaita";
        description = ''
          Icon theme name inside the package (a directory under share/icons).
          Lookup does not follow the theme's `Inherits=`: icons that only a
          parent theme has need `overrides`.
        '';
      };
      overrides = lib.mkOption {
        type = lib.types.attrsOf lib.types.path;
        default = { };
        description = "Per-slot icon files replacing the theme's.";
      };
    };

    logo = lib.mkOption {
      type = lib.types.path;
      default = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg";
      defaultText = lib.literalExpression ''"''${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg"'';
      description = "SVG shown in place of the Apple logo in the menu bar.";
    };

    shellConfig = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      description = "The generated QML tree (shared with the home-manager module).";
    };

    internal.greeterLua = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      internal = true;
      description = "The generated greeter Hyprland config.";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (cfg.vpn.nebula.withoutPassword && nebulaNetworks != [ ]) {
        security.polkit.extraConfig = ''
          // Orchard: System Settings > VPN toggles these Nebula units.
          polkit.addRule(function (action, subject) {
            var units = ${builtins.toJSON (map (n: "nebula@${n.name}.service") nebulaNetworks)};
            if (action.id === "org.freedesktop.systemd1.manage-units" &&
                subject.user === ${builtins.toJSON cfg.user} &&
                subject.local && subject.active &&
                units.indexOf(action.lookup("unit")) >= 0 &&
                ["start", "stop", "restart"].indexOf(action.lookup("verb")) >= 0) {
              return polkit.Result.YES;
            }
          });
        '';
      })
      {
        programs.orchard = {
          inherit shellConfig;
          internal.greeterLua = render.renderGreeter {
            inherit (cfg) monitors;
            xkb = { inherit (config.services.xserver.xkb) layout variant options; };
            qml = shellConfig;
            quickshell = cfg.quickshellPackage;
            hyprland = config.programs.hyprland.package;
          };
        };

        assertions = [
          {
            assertion = lib.versionAtLeast config.programs.hyprland.package.version "0.57";
            message = "orchard needs Hyprland >= 0.57 (Lua config); follow nixpkgs-unstable";
          }
          {
            assertion = lib.versionAtLeast cfg.quickshellPackage.version "0.3";
            message = "orchard needs Quickshell >= 0.3; follow nixpkgs-unstable";
          }
          {
            assertion = config.users.users ? ${cfg.user};
            message = "programs.orchard.user '${cfg.user}' is not in users.users";
          }
        ]
        ++ map (u: {
          assertion = config.users.users ? ${u.name};
          message = "programs.orchard.extraUsers: '${u.name}' is not in users.users";
        }) cfg.extraUsers
        ++ [
          {
            assertion = lib.allUnique (map (u: u.name) loginUsers);
            message = "programs.orchard.extraUsers repeats an account (or lists programs.orchard.user)";
          }
        ];

        warnings = lib.concatMap (
          u:
          lib.optional (
            !(config ? home-manager && (config.home-manager.users.${u.name}.programs.orchard.enable or false))
          ) "programs.orchard: no home-manager user '${u.name}' enables programs.orchard; the session will start with Hyprland's stock config"
        ) loginUsers;

        programs.hyprland = {
          enable = true;
          withUWSM = true;
          package = lib.mkIf cfg.hyprlandMinimizePatch (
            lib.mkDefault (
              pkgs.hyprland.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [ ../patches/hyprland-client-minimize.patch ];
              })
            )
          );
        };

        # Secret Service for browsers, Electron apps and NetworkManager
        # secrets. The login password unlocks the login keyring: NixOS's
        # keyring module adds it to the `login` PAM service, which greetd's
        # stack includes.
        services.gnome.gnome-keyring.enable = serviceDefault true;

        # User pictures for the login screen. Homes are private, so the
        # greeter can't read ~/.face; the session hands it to AccountsService
        # (home-manager's orchard-face), which keeps a world-readable copy in
        # /var/lib/AccountsService/icons/<user>.
        services.accounts-daemon.enable = serviceDefault true;

        # Password check for the Quickshell lock screen (lock.qml). It also
        # unlocks the login keyring, should something have locked it.
        security.pam.services.orchard-lock.enableGnomeKeyring =
          lib.mkDefault config.services.gnome.gnome-keyring.enable;
        # nixpkgs would put pam_fprintd ahead of the password here once
        # fprintd is on, and the password prompt would wait for a finger
        # (or its timeout). The fingerprint has its own service below.
        security.pam.services.orchard-lock.fprintAuth = lib.mkIf cfg.lock.fingerprint (
          lib.mkOverride 900 false
        );

        # Fingerprint for the lock screen (lock.qml starts it only when this
        # file exists). A separate service, so the password conversation never
        # sits behind pam_fprintd. A fingerprint does not unlock the keyring.
        security.pam.services.orchard-lock-fingerprint = lib.mkIf cfg.lock.fingerprint {
          text = ''
            auth sufficient ${config.services.fprintd.package}/lib/security/pam_fprintd.so
            auth required pam_deny.so
            account required pam_permit.so
          '';
        };

        # The shell is the polkit agent unless polkitAgent.enable is off;
        # only one agent can register for the session.
        systemd.user.services.hyprpolkitagent = lib.mkIf (!cfg.polkitAgent.enable) {
          description = "Hyprland polkit authentication agent";
          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          after = [ "graphical-session.target" ];
          serviceConfig = {
            ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
            Restart = "on-failure";
          };
        };

        # programs.hyprland enables xdg.portal and adds its own portal.
        # GNOME's answers Settings only: the gtk one has no accent-color,
        # the only place libadwaita reads the accent from. Hyprland's
        # package ships the rest of this file (default=hyprland;gtk).
        xdg.portal = {
          extraPortals = [
            pkgs.xdg-desktop-portal-gtk
            pkgs.xdg-desktop-portal-gnome
          ];
          config.hyprland = {
            default = [
              "hyprland"
              "gtk"
            ];
            "org.freedesktop.impl.portal.Settings" = [
              "gnome"
              "gtk"
            ];
          };
        };

        services.upower.enable = lib.mkDefault true;

        # Services the shell talks to: Quickshell.Networking and nmcli
        # (Wi-Fi, Network, VPN), Quickshell's PipeWire service and wpctl
        # (Sound, volume keys), monitor-sensor (automatic brightness).
        # Defaults, as GNOME and Plasma set theirs.
        networking.networkmanager.enable = lib.mkDefault true;
        services.pipewire.enable = lib.mkDefault true;
        hardware.sensor.iio.enable = lib.mkDefault true;

        hardware.bluetooth.enable = lib.mkDefault true;

        # Removable media in Nautilus: udisks2 mounts USB drives and SD cards
        # for the active session (no password, polkit's defaults), gvfs adds
        # its volume monitor, MTP phones, Trash and network shares. Both are
        # off in NixOS unless a desktop manager turns them on.
        services.udisks2.enable = serviceDefault true;
        services.gvfs.enable = serviceDefault true;

        # Low Power Mode in Battery settings switches power-profiles-daemon's
        # profile and hides itself without it. Left off when TLP or
        # auto-cpufreq manage power instead: nixpkgs refuses either with it.
        # (TuneD turns it off itself and offers the same D-Bus API.)
        services.power-profiles-daemon.enable = serviceDefault (
          !config.services.tlp.enable && !config.services.auto-cpufreq.enable
        );

        # Printing: CUPS on localhost only (NixOS's default: nothing shared,
        # no port opened), and Avahi so cups-browsed finds IPP Everywhere /
        # AirPrint printers on the network. Avahi answers mDNS on UDP 5353
        # (its openFirewall default opens that port); set
        # services.avahi.enable = false to keep the machine quiet.
        services.printing.enable = serviceDefault true;
        services.avahi = {
          enable = serviceDefault true;
          nssmdns4 = serviceDefault true;
        };

        # YubiKey PINs and key passphrases in an Orchard dialog. Weaker than
        # an explicit setting, stronger than a desktop module's mkDefault
        # (Plasma sets pinentry-qt that way), so neither conflicts.
        programs.gnupg.agent.pinentryPackage = lib.mkIf cfg.pinentry.enable (
          lib.mkOverride 900 cfg.pinentry.package
        );
        # pinentry-gnome3 (the fallback) asks gcr's prompter over D-Bus.
        services.dbus.packages = lib.mkIf cfg.pinentry.enable [ pkgs.gcr_3 ];

        environment.systemPackages = [
          cfg.quickshellPackage
        ]
        ++ lib.optional cfg.bluetooth.pairingAgent (shellLib.btAgent { inherit pkgs; })
        ++ (with pkgs; [
          brightnessctl
          grim
          slurp
          wl-clipboard
          # Spotlight clipboard history
          cliphist
          # Spotlight maths (qalc)
          libqalculate
          libnotify
          # Finder stand-in / app icons for the Dock.
          nautilus
          # gio for Empty Trash
          glib
          whitesur-icon-theme
          # The greeter (no home) finds the macOS cursor here.
          apple-cursor
          # Cmd+Shift+3/4/5, the Control Centre button and the toolbar.
          (shellLib.screenshotCmd { inherit pkgs; })
          networkmanagerapplet # nm-applet: NetworkManager's secret agent (Wi-Fi/VPN passwords)
          blueman
          pavucontrol
        ]);
      }

      (lib.mkIf cfg.greeter.enable {
        # Quickshell login screen (greeter.qml) inside a bare Hyprland run
        # by greetd as the `greeter` user; replaces tuigreet. Plain
        # Hyprland, not start-hyprland: that watchdog restarts a crashed
        # compositor in --safe-mode, which ignores -c and loads the stock
        # config (SUPER+Q terminal) as `greeter`. Here a crash just exits
        # and greetd restarts the greeter. greeter.lua exits Hyprland when
        # the greeter quits, so greetd then starts the real session.
        # greetd's `greeter` user has no home (/var/empty); greeter.lua
        # points Quickshell's dirs at the runtime dir. Power buttons need
        # no polkit rule: logind's stock policy allows
        # suspend/reboot/poweroff for the active local session.
        # HYPRLAND_NO_SD_TARGET: started outside systemd, Hyprland would start
        # hyprland-session.target (so graphical-session.target) in the
        # greeter's user manager, bringing up the polkit agent and the
        # portals as `greeter`. They lost the display when the greeter's
        # Hyprland exited at login and crashed (xdph in libwayland-client).
        services.greetd = {
          enable = true;
          settings.default_session = {
            command = "env HYPRLAND_NO_SD_TARGET=1 ${lib.getExe' config.programs.hyprland.package "Hyprland"} -c ${pkgs.writeText "greeter.lua" cfg.internal.greeterLua}";
            user = "greeter";
          };
        };
      })

      (lib.mkIf cfg.appStore.enable {
        services.flatpak.enable = true;
        # Bazaar itself is per user (home-manager's appStore.enable); its
        # daemon and search provider are D-Bus-activated, which needs the
        # services on the bus, not on PATH.
        services.dbus.packages = [ pkgs.bazaar ];
        # Flatpak ships no remotes; Bazaar lists only what they offer.
        systemd.services.orchard-flathub = {
          description = "Add the Flathub Flatpak remote";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          path = [ pkgs.flatpak ];
          script = "flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo";
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        };
      })

      (lib.mkIf cfg.localsearch.enable {
        # Spotlight/Nautilus file index.
        services.gnome.localsearch.enable = true;
        # The miner is D-Bus-activated, so without this the first Spotlight
        # query finds nothing until something else wakes it. Starting it at
        # login lets the index build before it is needed. The unit comes from
        # the package, hence a drop-in.
        systemd.user.services."localsearch-3" = {
          overrideStrategy = "asDropin";
          wantedBy = [ "graphical-session.target" ];
          # Upstream requires XDG_SESSION_CLASS=user in the user manager's
          # environment, which this session never imports, so the unit was
          # skipped both at login and on D-Bus activation. An empty
          # assignment clears the condition.
          unitConfig.ConditionEnvironment = "";
        };
      })
    ]
  );
}
