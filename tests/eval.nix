{ pkgs, self }:
let
  inherit (pkgs) lib;
  nixosModule = {
    # apple-cursor (the greeter's macOS cursor) is unfree.
    nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "apple_cursor";
    users.users.alice.isNormalUser = true;
    fileSystems."/" = {
      device = "/dev/vda1";
      fsType = "ext4";
    };
    boot.loader.grub.device = "nodev";
    system.stateVersion = "25.05";
  };
  enableShell = {
    programs.orchard = {
      enable = true;
      user = "alice";
      # The patch makes Hyprland a local build; the toplevels here should
      # come from the binary cache. `eval-hyprland-patch` covers it.
      hyprlandMinimizePatch = lib.mkDefault false;
    };
  };
  # Test systems are for the platform the checks run on: an x86_64 system
  # pulled into checks.aarch64-linux would need x86 builds (the generated
  # shell config) that crash under emulation on 16k-page kernels.
  mkSystem =
    modules:
    self.inputs.nixpkgs.lib.nixosSystem {
      inherit (pkgs.stdenv.hostPlatform) system;
      modules = [ nixosModule ] ++ modules;
    };
  # A toplevel's .drv path, recorded without its string context: the checks
  # prove the system evaluates, without building (or fetching) it.
  drvPathOf = config: builtins.unsafeDiscardStringContext config.system.build.toplevel.drvPath;

  warnText = "no home-manager user 'alice' enables programs.orchard";
  assertText = "programs.orchard (home-manager) needs the NixOS module: set programs.orchard.enable and .user in your NixOS config";
  failedAssertions = config: map (a: a.message) (lib.filter (a: !a.assertion) config.assertions);

  hmUser = {
    home.stateVersion = "25.05";
    home.username = "alice";
    home.homeDirectory = "/home/alice";
  };
  hmModules = [
    self.inputs.home-manager.nixosModules.home-manager
    {
      home-manager.sharedModules = [ self.homeManagerModules.default ];
      # So the system's allowUnfreePredicate applies to the user's packages.
      home-manager.useGlobalPkgs = true;
    }
  ];

  nixosOnly =
    (mkSystem [
      self.nixosModules.default
      enableShell
    ]).config;

  withTlp =
    (mkSystem [
      self.nixosModules.default
      enableShell
      { services.tlp.enable = true; }
    ]).config;

  # A host's own mkDefault (as a shared base config would set it) wins over
  # the module's service defaults instead of conflicting with them.
  hostDefaultsOff =
    (mkSystem [
      self.nixosModules.default
      enableShell
      {
        services.gnome.gnome-keyring.enable = lib.mkDefault false;
        services.udisks2.enable = lib.mkDefault false;
        services.gvfs.enable = lib.mkDefault false;
        services.power-profiles-daemon.enable = lib.mkDefault false;
        services.printing.enable = lib.mkDefault false;
        services.avahi = {
          enable = lib.mkDefault false;
          nssmdns4 = lib.mkDefault false;
        };
      }
    ]).config;

  # Every service the module turns on, turned off again without mkForce.
  servicesOff =
    (mkSystem [
      self.nixosModules.default
      enableShell
      {
        networking.networkmanager.enable = false;
        services.pipewire.enable = false;
        hardware.sensor.iio.enable = false;
        hardware.bluetooth.enable = false;
        services.upower.enable = false;
        services.gnome.gnome-keyring.enable = false;
        services.udisks2.enable = false;
        services.gvfs.enable = false;
        services.power-profiles-daemon.enable = false;
        services.printing.enable = false;
        services.avahi.enable = false;
      }
    ]).config;
  # fprintd on: the lock screen takes a fingerprint, in a service of its own.
  withFingerprint =
    (mkSystem [
      self.nixosModules.default
      enableShell
      { services.fprintd.enable = true; }
    ]).config;
  # Whether a PAM service unlocks the login keyring.
  unlocksKeyring =
    config: name: lib.hasInfix "pam_gnome_keyring.so" config.security.pam.services.${name}.text;

  full =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard.enable = true;
          };
        }
      ]
    )).config;

  # The same system with the shell's Bluetooth pairing agent turned off.
  noBtAgent =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        { programs.orchard.bluetooth.pairingAgent = false; }
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard.enable = true;
          };
        }
      ]
    )).config;
  # PIN prompts: yubikey-agent and both gpg-agents (NixOS', home-manager's)
  # with nothing else set, a desktop module's mkDefault, an explicit choice.
  pinentrySystem =
    extra: hmExtra:
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        {
          services.yubikey-agent.enable = true;
          programs.gnupg.agent.enable = true;
        }
        extra
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard.enable = true;
            services.gpg-agent.enable = true;
          }
          // hmExtra;
        }
      ]
    )).config;
  pinentryNames =
    config:
    let
      nameOf = p: if p == null then null else p.name;
    in
    {
      nixos = nameOf config.programs.gnupg.agent.pinentryPackage;
      yubikey = map nameOf (config.systemd.user.services.yubikey-agent.path or [ ]);
      hm = nameOf config.home-manager.users.alice.services.gpg-agent.pinentry.package;
    };

  # Two accounts on the login screen; Flatpak for the machine and the App
  # Store for bob alone.
  appStoreFull =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        {
          users.users.bob.isNormalUser = true;
          programs.orchard.displayName = "Alice";
          programs.orchard.extraUsers = [
            {
              name = "bob";
              displayName = "Bob";
            }
          ];
          programs.orchard.appStore.enable = true;
        }
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard.enable = true;
          };
          home-manager.users.bob = {
            home.stateVersion = "25.05";
            home.username = "bob";
            home.homeDirectory = "/home/bob";
            programs.orchard.enable = true;
            programs.orchard.appStore.enable = true;
          };
        }
      ]
    )).config;
  hasPackage = name: config: lib.any (p: (p.pname or p.name or "") == name) config.environment.systemPackages;
  hasHomePackage =
    name: config: user:
    lib.any (p: (p.pname or p.name or "") == name) config.home-manager.users.${user}.home.packages;
  bazaarEntry =
    config: user: config.home-manager.users.${user}.xdg.desktopEntries."io.github.kolunmi.Bazaar" or null;
  hasBtAgent = config: lib.any (p: (p.name or "") == "orchard-bt-agent") config.environment.systemPackages;
  # home-manager keeps dconf lists as GVariant text ("@as ['!AuthAgent']").
  bluemanPlugins = config: config.home-manager.users.alice.dconf.settings."org/blueman/general".plugin-list or null;

  # A NixOS wallpaper becomes the user's default, so the shell, lock screen
  # and greeter all use the same local file.
  wallpaperFull =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        { programs.orchard.wallpaper = "/etc/wallpaper.jpg"; }
      ]
      ++ hmModules
      ++ [ hmOnlyUser ]
    )).config;
  wallpaperHm = wallpaperFull.home-manager.users.alice;

  # NixOS's keyboard layout reaches the session and the greeter.
  xkbFull =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        {
          services.xserver.xkb = {
            layout = "fr";
            variant = "azerty";
          };
        }
      ]
      ++ hmModules
      ++ [ hmOnlyUser ]
    )).config;
  xkbLua = ''xkb = { layout = "fr", options = "terminate:ctrl_alt_bksp", variant = "azerty" }'';

  # appearance.enable = false leaves Ghostty's theme and font, and the
  # cursor, to the user.
  plainHm =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard = {
              enable = true;
              appearance.enable = false;
            };
          };
        }
      ]
    )).config.home-manager.users.alice;
  plainGhostty = plainHm.programs.ghostty.settings;

  # The opt-in app set.
  appsHm =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard = {
              enable = true;
              apps.enable = true;
            };
          };
        }
      ]
    )).config.home-manager.users.alice;

  # Night Shift with a schedule, and turned off.
  nightHm =
    orchard:
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard = {
              enable = true;
            }
            // orchard;
          };
        }
      ]
    )).config.home-manager.users.alice;
  nightScheduled = nightHm {
    nightShift = {
      temperature = 3400;
      schedule = {
        from = "21:30";
        to = "06:45";
      };
    };
  };
  nightOff = nightHm { nightShift.enable = false; };
  hasNightShiftCmd = hm: lib.any (p: lib.getName p == "orchard-nightshift") hm.home.packages;

  # Another terminal: Ghostty is neither installed nor enabled.
  footSystem =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
      ]
      ++ hmModules
      ++ [
        {
          home-manager.users.alice = {
            imports = [ hmUser ];
            programs.orchard = {
              enable = true;
              terminal = "foot";
            };
          };
        }
      ]
    )).config;
  hasGhostty = lib.any (p: lib.getName p == "ghostty");

  # The home-manager module is on but the NixOS module is not imported at
  # all (a), or is imported but disabled (b).
  hmOnlyUser = {
    home-manager.users.alice = {
      imports = [ hmUser ];
      programs.orchard.enable = true;
    };
  };
  hmNoNixosA = (mkSystem (hmModules ++ [ hmOnlyUser ])).config;
  hmNoNixosB =
    (mkSystem (
      [
        self.nixosModules.default
        enableShell
        { programs.orchard.enable = lib.mkForce false; }
      ]
      ++ hmModules
      ++ [ hmOnlyUser ]
    )).config;
  hmMessages = config: failedAssertions config.home-manager.users.alice;

  hyprlandPatches =
    on:
    map toString
      (mkSystem [
        self.nixosModules.default
        enableShell
        { programs.orchard.hyprlandMinimizePatch = on; }
      ]).config.programs.hyprland.package.patches or [ ];
  hasMinimizePatch = lib.any (lib.hasSuffix "hyprland-client-minimize.patch");
in
{
  # hyprlandMinimizePatch adds the patch to the default Hyprland package, and
  # leaves the package alone when off (evaluated only, nothing is built).
  eval-hyprland-patch =
    assert lib.assertMsg (hasMinimizePatch (
      hyprlandPatches true
    )) "Hyprland package lacks the minimize patch";
    assert lib.assertMsg (
      !hasMinimizePatch (hyprlandPatches false)
    ) "minimize patch applied while disabled";
    pkgs.runCommand "eval-hyprland-patch" { } "touch $out";

  # The NixOS module alone evaluates, and warns that the home-manager half
  # is missing.
  eval-nixos-only =
    assert lib.assertMsg (lib.any (lib.hasInfix warnText) nixosOnly.warnings)
      "expected the missing-home-manager warning, got: ${builtins.toJSON nixosOnly.warnings}";
    assert lib.assertMsg (
      nixosOnly.services.greetd.enable && nixosOnly.programs.hyprland.enable
    ) "greetd/hyprland not enabled";
    # The services the shell talks to are on by default, and plain
    # (non-mkForce) settings turn them off.
    assert lib.assertMsg (
      nixosOnly.networking.networkmanager.enable
      && nixosOnly.services.pipewire.enable
      && nixosOnly.services.pipewire.wireplumber.enable
      && nixosOnly.hardware.sensor.iio.enable
    ) "NetworkManager, PipeWire or iio-sensor-proxy is not enabled";
    # The keyring is on, and both password prompts unlock it (greetd's stack
    # is nixpkgs' `include login`).
    assert lib.assertMsg (
      nixosOnly.services.gnome.gnome-keyring.enable
      && lib.hasInfix "auth substack login" nixosOnly.security.pam.services.greetd.text
      && unlocksKeyring nixosOnly "login"
      && unlocksKeyring nixosOnly "orchard-lock"
    ) "gnome-keyring is off, or greetd/orchard-lock don't unlock it";
    assert lib.assertMsg (
      !unlocksKeyring servicesOff "login" && !unlocksKeyring servicesOff "orchard-lock"
    ) "with the keyring off, login/orchard-lock still load pam_gnome_keyring";
    # The fingerprint is a conversation of its own: the password service
    # never waits behind pam_fprintd, and without fprintd there is none.
    assert lib.assertMsg (
      !(nixosOnly.security.pam.services ? orchard-lock-fingerprint)
      && !lib.hasInfix "pam_fprintd.so" nixosOnly.security.pam.services.orchard-lock.text
    ) "orchard-lock-fingerprint is defined without fprintd, or orchard-lock offers a fingerprint";
    assert lib.assertMsg (
      lib.hasInfix "pam_fprintd.so" withFingerprint.security.pam.services.orchard-lock-fingerprint.text
      && !lib.hasInfix "pam_fprintd.so" withFingerprint.security.pam.services.orchard-lock.text
      && !lib.hasInfix "pam_unix.so" withFingerprint.security.pam.services.orchard-lock-fingerprint.text
    ) "with fprintd, orchard-lock-fingerprint is not fingerprint-only";
    assert lib.assertMsg (
      nixosOnly.services.udisks2.enable && nixosOnly.services.gvfs.enable
    ) "udisks2 or gvfs is not enabled";
    assert lib.assertMsg nixosOnly.services.power-profiles-daemon.enable
      "power-profiles-daemon is not enabled";
    # With TLP managing power it stays off, and the system still evaluates
    # (nixpkgs asserts the two never run together).
    assert lib.assertMsg (
      !withTlp.services.power-profiles-daemon.enable && drvPathOf withTlp != ""
    ) "power-profiles-daemon is on next to TLP";
    # CUPS stays local; Avahi brings printer discovery.
    assert lib.assertMsg (
      nixosOnly.services.printing.enable
      && nixosOnly.services.printing.listenAddresses == [ "localhost:631" ]
      && !nixosOnly.services.printing.openFirewall
      && nixosOnly.services.avahi.enable
      && nixosOnly.services.printing.browsed.enable
    ) "CUPS is not local-only, or printer discovery is off";
    assert lib.assertMsg (
      !servicesOff.networking.networkmanager.enable
      && !servicesOff.services.pipewire.enable
      && !servicesOff.hardware.sensor.iio.enable
      && !servicesOff.hardware.bluetooth.enable
      && !servicesOff.services.upower.enable
      && !servicesOff.services.udisks2.enable
      && !servicesOff.services.gvfs.enable
      && !servicesOff.services.power-profiles-daemon.enable
      && !servicesOff.services.printing.enable
      && !servicesOff.services.avahi.enable
      && !servicesOff.services.printing.browsed.enable
    ) "a plain `false` did not turn a default service off";
    assert lib.assertMsg (
      !hostDefaultsOff.services.gnome.gnome-keyring.enable
      && !hostDefaultsOff.services.udisks2.enable
      && !hostDefaultsOff.services.gvfs.enable
      && !hostDefaultsOff.services.power-profiles-daemon.enable
      && !hostDefaultsOff.services.printing.enable
      && !hostDefaultsOff.services.avahi.enable
      && !hostDefaultsOff.services.avahi.nssmdns4
    ) "a host's own mkDefault did not win over a service default";
    pkgs.runCommand "eval-nixos-only" { } ''
      echo ${drvPathOf nixosOnly} > $out
    '';

  # Both modules on: evaluates, no warning, and the user's Hyprland config
  # is generated.
  eval-full =
    assert lib.assertMsg (
      !lib.any (lib.hasInfix warnText) full.warnings
    ) "unexpected missing-home-manager warning: ${builtins.toJSON full.warnings}";
    assert lib.assertMsg (
      hmMessages full == [ ]
    ) "unexpected failed assertions: ${builtins.toJSON (hmMessages full)}";
    assert lib.assertMsg (lib.hasInfix ''"SUPER + SHIFT + 3"''
      full.home-manager.users.alice.xdg.configFile."hypr/hyprland.lua".text
    ) "generated hyprland.lua lacks the screenshot bind";
    assert lib.assertMsg (
      full.home-manager.users.alice.programs.orchard.wallpaper == null
    ) "wallpaper should default to null";
    # The App Store is opt-in: off adds nothing; on brings Flatpak, the
    # Flathub remote, Bazaar and its "App Store" entry with the Mac icon.
    assert lib.assertMsg (
      !full.services.flatpak.enable && !hasPackage "bazaar" full && bazaarEntry full "alice" == null
    ) "appStore is off by default but Flatpak, Bazaar or its entry is present";
    assert lib.assertMsg (
      appStoreFull.services.flatpak.enable
      && lib.hasInfix "flathub.flatpakrepo" appStoreFull.systemd.services.orchard-flathub.script
      && hasHomePackage "bazaar" appStoreFull "bob"
      && (bazaarEntry appStoreFull "bob").name == "App Store"
      && (bazaarEntry appStoreFull "bob").icon == "Appstore"
    ) "appStore.enable lacks Flatpak, the Flathub remote, or bob's Bazaar and App Store entry";
    assert lib.assertMsg (
      full.services.accounts-daemon.enable
      && lib.hasInfix "SetIconFile"
        (builtins.readFile (lib.head (lib.toList full.home-manager.users.alice.systemd.user.services.orchard-face.Service.ExecStart)))
      && full.home-manager.users.alice.systemd.user.paths.orchard-face.Path.PathChanged == "%h/.face"
    ) "~/.face does not reach the login screen: AccountsService or the orchard-face units are missing";
    assert lib.assertMsg (
      !hasPackage "bazaar" appStoreFull
      && !hasHomePackage "bazaar" appStoreFull "alice"
      && bazaarEntry appStoreFull "alice" == null
    ) "the App Store reached alice, who did not enable it";
    assert lib.assertMsg (
      lib.hasInfix
        ''users: [{"displayName":"Alice","name":"alice"},{"displayName":"Bob","name":"bob"}]''
        (builtins.readFile "${appStoreFull.programs.orchard.shellConfig}/Machine.qml")
    ) "Machine.qml does not list both login accounts, alice first";
    assert lib.assertMsg (wallpaperHm.programs.orchard.wallpaper == "/etc/wallpaper.jpg")
      "NixOS wallpaper did not reach the home-manager default: ${toString wallpaperHm.programs.orchard.wallpaper}";
    assert lib.assertMsg
      (lib.elem ''ORCHARD_WALLPAPER="/etc/wallpaper.jpg"'' wallpaperHm.systemd.user.services.quickshell.Service.Environment)
      "quickshell.service lacks the wallpaper: ${builtins.toJSON wallpaperHm.systemd.user.services.quickshell.Service.Environment}";
    assert lib.assertMsg (
      full.home-manager.users.alice.programs.ghostty.settings.theme == [
        "light:Apple System Colors Light,dark:Apple System Colors"
      ]
    ) "Ghostty theme missing with appearance on";
    # orchard-theme owns the app look: home-manager writes none of its files
    # or dconf keys (an activation would undo System Settings' choice), and
    # the shell knows where the script is.
    assert lib.assertMsg (lib.all
      (f: !(full.home-manager.users.alice.xdg.configFile.${f}.enable or false))
      [
        "gtk-4.0/gtk.css"
        "Kvantum/kvantum.kvconfig"
        "qt5ct/qt5ct.conf"
        "qt6ct/qt6ct.conf"
        "ghostty/orchard-font"
      ]
    ) "home-manager still writes a file orchard-theme owns";
    assert lib.assertMsg
      (!(full.home-manager.users.alice.dconf.settings ? "org/gnome/desktop/interface"))
      "home-manager still writes org/gnome/desktop/interface: ${
        builtins.toJSON (full.home-manager.users.alice.dconf.settings."org/gnome/desktop/interface" or { })
      }";
    assert lib.assertMsg
      (lib.any (lib.hasPrefix "ORCHARD_THEME=/nix/store/") full.home-manager.users.alice.systemd.user.services.quickshell.Service.Environment)
      "quickshell.service lacks ORCHARD_THEME";
    assert lib.assertMsg
      (lib.elem "ORCHARD_GHOSTTY_FONT=1" full.home-manager.users.alice.systemd.user.services.quickshell.Service.Environment)
      "Ghostty's default font is Orchard's, but ORCHARD_GHOSTTY_FONT is unset";
    # Without the macOS look, Ghostty keeps only the session's own settings
    # (its title bar, SSH shell integration), no theme or font.
    assert lib.assertMsg (
      plainGhostty == {
        window-decoration = [ "client" ];
        shell-integration-features = [ "ssh-env,ssh-terminfo" ];
      }
    ) "appearance.enable = false still sets Ghostty settings: ${builtins.toJSON plainGhostty}";
    assert lib.assertMsg (lib.hasInfix ''cursor = { name = "macOS", size = 24 }''
      full.home-manager.users.alice.xdg.configFile."hypr/hyprland.lua".text
    ) "hyprland.lua lacks the Apple cursor with appearance on";
    assert lib.assertMsg (
      !lib.hasInfix "cursor = {" plainHm.xdg.configFile."hypr/hyprland.lua".text
    ) "appearance.enable = false still sets the cursor in hyprland.lua";
    assert lib.assertMsg (
      full.home-manager.users.alice.programs.ghostty.enable
      && hasGhostty full.home-manager.users.alice.home.packages
    ) "the default terminal (Ghostty) is not installed";
    assert lib.assertMsg (
      !footSystem.home-manager.users.alice.programs.ghostty.enable
      && !hasGhostty footSystem.home-manager.users.alice.home.packages
      && !hasGhostty footSystem.environment.systemPackages
    ) "terminal = \"foot\" still installs Ghostty";
    # Night Shift: hyprsunset and its command by default, no schedule; a
    # schedule becomes hyprsunset profiles; off removes both.
    assert lib.assertMsg (
      full.home-manager.users.alice.services.hyprsunset.enable
      && full.home-manager.users.alice.services.hyprsunset.settings.profile == [ ]
      && full.home-manager.users.alice.services.hyprsunset.extraArgs == [ "--identity" ]
      && hasNightShiftCmd full.home-manager.users.alice
    ) "Night Shift is not on by default, or has a schedule";
    assert lib.assertMsg (
      let
        conf = nightScheduled.xdg.configFile."hypr/hyprsunset.conf".text;
      in
      lib.hasInfix "time=06:45" (lib.replaceStrings [ " " ] [ "" ] conf)
      && lib.hasInfix "time=21:30" (lib.replaceStrings [ " " ] [ "" ] conf)
      && lib.hasInfix "temperature=3400" (lib.replaceStrings [ " " ] [ "" ] conf)
      && nightScheduled.services.hyprsunset.extraArgs == [ ]
    ) "the Night Shift schedule is not in hyprsunset.conf";
    assert lib.assertMsg (
      !nightOff.services.hyprsunset.enable && !hasNightShiftCmd nightOff
    ) "nightShift.enable = false still runs hyprsunset";
    # Idle defaults: dim, lock, then display off, each with its own listener.
    assert lib.assertMsg (
      map (l: l.timeout) full.home-manager.users.alice.services.hypridle.settings.listener == [
        270
        300
        305
      ]
    ) "unexpected hypridle listeners: ${builtins.toJSON full.home-manager.users.alice.services.hypridle.settings.listener}";
    assert lib.assertMsg (lib.hasInfix ''hl.dsp.dpms({ action = "off" })''
      full.home-manager.users.alice.xdg.configFile."hypr/hypridle.conf".text
    ) "generated hypridle.conf lacks the display-off command";
    assert lib.assertMsg (lib.hasInfix xkbLua
      xkbFull.home-manager.users.alice.xdg.configFile."hypr/hyprland.lua".text
    ) "hyprland.lua lacks NixOS's keyboard layout";
    assert lib.assertMsg (lib.hasInfix xkbLua xkbFull.programs.orchard.internal.greeterLua)
      "greeter.lua lacks NixOS's keyboard layout";
    pkgs.runCommand "eval-full" { } ''
      echo ${drvPathOf full} > $out
    '';

  # The service route (lib/serviceCmd.nix): hypridle's and hyprsunset's
  # wrappers render their configs from the state files the shell writes,
  # orchard-services writes them, and lockedSettings reaches defaults.json.
  service-cmds =
    let
      hm = nightHm {
        nightShift.schedule = {
          from = "21:30";
          to = "06:45";
        };
        idle.lockAfter = null;
        lockedSettings = [ "idle.*" ];
      };
      defaults = builtins.fromJSON hm.xdg.configFile."orchard/defaults.json".text;
      exec = name: lib.head (lib.toList hm.systemd.user.services.${name}.Service.ExecStart);
      nightshiftCmd = lib.getExe (lib.findFirst (p: p.name == "orchard-nightshift") null hm.home.packages);
      servicesCmd = lib.removePrefix "ORCHARD_SERVICES=" (
        lib.findFirst (lib.hasPrefix "ORCHARD_SERVICES=") null hm.systemd.user.services.quickshell.Service.Environment
      );
    in
    assert lib.assertMsg (
      defaults.locked == [ "idle.*" ]
      && defaults.values."idle.lockAfter" == 0
      && defaults.values."idle.dimAfter" == 270
      && defaults.values."nightShift.schedule"
      && defaults.values."nightShift.from" == "21:30"
      && defaults.values."nightShift.to" == "06:45"
      && defaults.values."nightShift.temperature" == 4000
    ) "unexpected service keys in defaults.json: ${builtins.toJSON defaults}";
    pkgs.runCommand "service-cmds" { nativeBuildInputs = [ pkgs.coreutils ]; } ''
      export HOME=$TMPDIR/home XDG_RUNTIME_DIR=$TMPDIR/run
      unset XDG_STATE_HOME XDG_CONFIG_HOME
      mkdir -p $HOME $XDG_RUNTIME_DIR
      state=$HOME/.local/state/orchard
      # `a && b` and `! a` don't stop a script under errexit: check explicitly.
      has() { grep -qE "$1" "$2" || { echo "missing /$1/ in $2:"; cat "$2"; exit 1; }; }
      lacks() { if grep -qE "$1" "$2"; then echo "unexpected /$1/ in $2:"; cat "$2"; exit 1; fi; }
      is() { [ "$(cat "$1")" = "$2" ] || { echo "$1 is not '$2'"; cat "$1"; exit 1; }; }
      # Without a state file: the Nix values (dim 270, no lock, off 305).
      timeout 3 ${exec "hypridle"} || true
      conf=$XDG_RUNTIME_DIR/orchard/hypridle.conf
      has '^ *timeout *= *270$' $conf
      has '^ *timeout *= *305$' $conf
      lacks '^ *timeout *= *300$' $conf
      has 'hl.dsp.dpms' $conf
      has 'lock_cmd' $conf
      # The shell's values take over; 0 is never.
      ${servicesCmd} idle 0 100 200 || true
      is $state/idle "0 100 200"
      timeout 3 ${exec "hypridle"} || true
      has '^ *timeout *= *100$' $conf
      has '^ *timeout *= *200$' $conf
      lacks '^ *timeout *= *(270|305)$' $conf
      if ${servicesCmd} idle 1 x 3 2>/dev/null; then echo "a bad value was accepted"; exit 1; fi
      # hyprsunset: the schedule from Nix, then the shell's none.
      timeout 3 ${exec "hyprsunset"} || true
      sun=$XDG_RUNTIME_DIR/orchard/sunset/hypr/hyprsunset.conf
      has 'time *= *21:30' $sun
      has 'temperature *= *4000' $sun
      has 'time *= *06:45' $sun
      ${servicesCmd} nightshift 2500 - - || true
      is $state/nightshift "2500 - -"
      timeout 3 ${exec "hyprsunset"} || true
      if [ -s $sun ]; then echo "schedule not removed"; cat $sun; exit 1; fi
      # The button's choice outlives hyprsunset: without a schedule the
      # wrapper starts it tinted when the button was left on (hyprctl fails
      # here, the file is still written), untinted otherwise.
      log=$TMPDIR/sunset.log
      timeout 3 ${exec "hyprsunset"} > $log 2>&1 || true
      has 'identity passed' $log
      ${nightshiftCmd} on || true
      [ -e $state/nightshift-on ] || { echo "on was not kept"; exit 1; }
      timeout 3 ${exec "hyprsunset"} > $log 2>&1 || true
      lacks 'identity passed' $log
      has '2500' $log
      ${nightshiftCmd} off || true
      if [ -e $state/nightshift-on ]; then echo "off was not kept"; exit 1; fi
      # With a schedule the choice is not kept.
      ${servicesCmd} nightshift 2500 21:30 06:45 || true
      ${nightshiftCmd} on || true
      if [ -e $state/nightshift-on ]; then echo "kept under a schedule"; exit 1; fi
      touch $out
    '';

  # A Nebula network gets a polkit rule for exactly its unit and the login
  # user; withoutPassword = false leaves no rule.
  eval-nebula =
    let
      nebulaSystem =
        extra:
        (mkSystem [
          self.nixosModules.default
          enableShell
          {
            services.nebula.networks.home = {
              ca = "/etc/nebula/ca.crt";
              cert = "/etc/nebula/host.crt";
              key = "/etc/nebula/host.key";
              tun.device = "nebula0";
            };
          }
          extra
        ]).config;
      nebulaRule = (nebulaSystem { }).security.polkit.extraConfig;
    in
    assert lib.assertMsg (lib.hasInfix ''["nebula@home.service"]'' nebulaRule)
      "polkit rule lacks the Nebula unit: ${nebulaRule}";
    assert lib.assertMsg (lib.hasInfix ''subject.user === "alice"'' nebulaRule)
      "polkit rule is not limited to the login user: ${nebulaRule}";
    assert lib.assertMsg (
      !lib.hasInfix "nebula@"
        (nebulaSystem { programs.orchard.vpn.nebula.withoutPassword = false; }).security.polkit.extraConfig
    ) "withoutPassword = false still adds the polkit rule";
    assert lib.assertMsg (
      !lib.hasInfix "nebula@" full.security.polkit.extraConfig
    ) "a polkit rule appeared without any Nebula network";
    pkgs.runCommand "eval-nebula" { } "touch $out";

  # The pairing agent is installed and blueman's own agent turned off by
  # default; turning the option off leaves both alone.
  eval-bt-agent =
    assert lib.assertMsg (hasBtAgent full) "orchard-bt-agent is not in systemPackages";
    assert lib.assertMsg (lib.hasInfix "'!AuthAgent'" (
      toString (bluemanPlugins full)
    )) "blueman's AuthAgent is not disabled: ${builtins.toJSON (bluemanPlugins full)}";
    assert lib.assertMsg (!hasBtAgent noBtAgent) "pairingAgent = false still installs orchard-bt-agent";
    assert lib.assertMsg (bluemanPlugins noBtAgent == null)
      "pairingAgent = false still changes blueman's plugins: ${builtins.toJSON (bluemanPlugins noBtAgent)}";
    pkgs.runCommand "eval-bt-agent" { } "touch $out";

  eval-pinentry =
    let
      plain = pinentryNames (pinentrySystem { } { });
      desktop = pinentryNames (
        pinentrySystem { programs.gnupg.agent.pinentryPackage = lib.mkDefault pkgs.pinentry-qt; } { }
      );
      chosen = pinentryNames (
        pinentrySystem { programs.gnupg.agent.pinentryPackage = pkgs.pinentry-curses; } {
          services.gpg-agent.pinentry.package = pkgs.pinentry-curses;
        }
      );
      off = pinentryNames (pinentrySystem { programs.orchard.pinentry.enable = false; } { });
      show = builtins.toJSON;
    in
    assert lib.assertMsg (
      plain.nixos == "orchard-pinentry"
      && plain.hm == "orchard-pinentry"
      && lib.elem "orchard-pinentry" plain.yubikey
    ) "orchard-pinentry is not the default pinentry: ${show plain}";
    assert lib.assertMsg (
      desktop.nixos == "orchard-pinentry"
    ) "a desktop module's mkDefault pinentry wins: ${show desktop}";
    assert lib.assertMsg (
      lib.hasPrefix "pinentry-curses" chosen.nixos && lib.hasPrefix "pinentry-curses" chosen.hm
    ) "an explicit pinentry is overridden: ${show chosen}";
    assert lib.assertMsg (
      off.nixos != "orchard-pinentry" && off.hm != "orchard-pinentry"
    ) "pinentry.enable = false still sets orchard-pinentry: ${show off}";
    pkgs.runCommand "eval-pinentry" { } "touch $out";

  # The shell is the polkit agent by default; hyprpolkitagent only without it.
  eval-polkit-agent =
    let
      machineOf = config: "${config.programs.orchard.shellConfig}/Machine.qml";
      hasHypr = config: config.systemd.user.services ? hyprpolkitagent;
      off = (pinentrySystem { programs.orchard.polkitAgent.enable = false; } { });
    in
    assert lib.assertMsg (!hasHypr full) "hyprpolkitagent still runs beside the shell's polkit agent";
    assert lib.assertMsg (hasHypr off) "polkitAgent.enable = false leaves no polkit agent";
    pkgs.runCommand "eval-polkit-agent" { } ''
      grep -qF 'readonly property bool polkitAgent: true' ${machineOf full} \
        || { echo "Machine.qml does not enable the polkit agent"; exit 1; }
      grep -qF 'readonly property bool polkitAgent: false' ${machineOf off} \
        || { echo "polkitAgent.enable = false still enables it in Machine.qml"; exit 1; }
      touch $out
    '';

  # Without the app set Orchard sets no file associations; with it the
  # generated mimeapps.list opens each type in its app.
  eval-apps =
    assert lib.assertMsg (
      !full.home-manager.users.alice.xdg.mimeApps.enable
    ) "file associations are set without apps.enable";
    pkgs.runCommand "eval-apps" { } ''
      f=${appsHm.xdg.configFile."mimeapps.list".source}
      for want in \
        inode/directory=org.gnome.Nautilus.desktop \
        application/zip=org.gnome.Nautilus.desktop \
        image/png=org.gnome.Loupe.desktop \
        application/pdf=org.gnome.Papers.desktop \
        text/plain=org.gnome.TextEditor.desktop \
        application/x-cd-image=gnome-disk-image-mounter.desktop; do
        mime=''${want%%=*} app=''${want#*=}
        line=$(grep -m1 "^$mime=" "$f") || { echo "no default for $mime"; cat "$f"; exit 1; }
        case "''${line#*=}" in
          "$app"|"$app;"*) ;;
          *) echo "$mime opens with ''${line#*=}, not $app"; exit 1 ;;
        esac
      done
      touch $out
    '';

  # defaults.json: home-manager's defaults equal lib/prefs.js's schema
  # (checked by the shell's own JS), and set options reach the file.
  prefs-defaults =
    let
      defaultsOf = hm: builtins.fromJSON hm.xdg.configFile."orchard/defaults.json".text;
      plain = defaultsOf full.home-manager.users.alice;
      set = defaultsOf (nightHm {
        dock.iconSize = 60;
        dock.pins = [ "foot" ];
        display.autoBrightness = true;
      });
      test = pkgs.writeText "tst_nixdefaults.qml" ''
        import QtQuick
        import QtTest
        import "lib/prefs.js" as P

        TestCase {
            name: "NixDefaults"
            function test_sameAsSchema() {
                var nix = ${builtins.toJSON plain};
                compare(nix.version, P.VERSION);
                compare(Object.keys(nix.values).sort(), P.keys());
                P.keys().forEach(function (k) {
                    // The wallpaper's default depends on the configuration.
                    if (k !== "wallpaper")
                        compare(nix.values[k], P.SCHEMA[k].default, k);
                });
                compare(P.parseDefaults(JSON.stringify(nix)).values, nix.values);
            }
        }
      '';
    in
    assert lib.assertMsg (
      set.values."dock.iconSize" == 60
      && set.values."dock.pins" == [ "foot" ]
      && set.values."display.autoBrightness"
    ) "set options missing from defaults.json: ${builtins.toJSON set.values}";
    pkgs.runCommand "prefs-defaults"
      {
        nativeBuildInputs = [ pkgs.qt6.qtdeclarative ];
        QT_QPA_PLATFORM = "offscreen";
        QML_IMPORT_PATH = "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml";
      }
      ''
        export HOME=$TMPDIR
        mkdir t && cp -r ${../shell/qml/lib} t/lib && cp ${test} t/tst_nixdefaults.qml
        qmltestrunner -input t/tst_nixdefaults.qml
        touch $out
      '';

  # The home-manager module without a working NixOS module reports the
  # friendly assertion rather than an obscure missing-attribute error.
  eval-hm-without-nixos =
    assert lib.assertMsg (lib.elem assertText (hmMessages hmNoNixosA))
      "(a) NixOS module not imported: missing friendly assertion, got: ${builtins.toJSON (hmMessages hmNoNixosA)}";
    assert lib.assertMsg (lib.elem assertText (hmMessages hmNoNixosB))
      "(b) NixOS module disabled: missing friendly assertion, got: ${builtins.toJSON (hmMessages hmNoNixosB)}";
    pkgs.runCommand "eval-hm-without-nixos" { } "touch $out";
}
