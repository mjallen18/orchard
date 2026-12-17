# Orchard

A macOS-inspired desktop shell for NixOS; today's compositor backend is
Hyprland. It is a
Quickshell-based menu bar, Dock, Control Centre, Spotlight, app switcher,
Mission Control, a System Settings window (Wi-Fi, Bluetooth, Network, VPN,
Battery, General, Appearance, Desktop & Dock, Displays, Keyboard, Trackpad,
Printers, Date & Time, Language & Region, Privacy & Security, Sound),
notifications (Notification Centre, opened from the clock, has a month
calendar), lock screen and login screen, plus an optional macOS look for
GTK/Qt apps. It ships as a NixOS module (greetd, UWSM, system packages) and a
home-manager module (Hyprland config, the shell, theming).

![The Orchard desktop: menu bar, Dock and wallpaper](docs/screenshots/desktop.jpg)

![Mission Control: the desktop's windows spread out, with the Spaces bar above](docs/screenshots/mission-control.jpg)

<p>
  <img src="docs/screenshots/control-centre.png" width="290" alt="Control Centre">
  <img src="docs/screenshots/sound-output.png" width="290" alt="Control Centre with the sound output list open">
</p>

<p>
  <img src="docs/screenshots/apple-menu.png" width="240" alt="The Apple menu">
  <img src="docs/screenshots/about.png" width="296" alt="About This Computer">
</p>

<p>
  <img src="docs/screenshots/notification.png" width="363" alt="A notification banner">
  <img src="docs/screenshots/volume.png" width="293" alt="The volume overlay">
</p>

<img src="docs/screenshots/spotlight.png" width="472" alt="Spotlight">

The wallpaper in these screenshots is an abstract gradient generated for
them. By default Orchard shows Bing's picture of the day; set
`programs.orchard.wallpaper` to use your own.

## Requirements

- nixpkgs-unstable (Hyprland >= 0.57 for the Lua config, Quickshell >= 0.3).
  The NixOS module asserts both versions.
- home-manager, with its NixOS module (`home-manager.nixosModules.home-manager`).
- NetworkManager, PipeWire and iio-sensor-proxy. The NixOS module enables
  them with `mkDefault`; the Wi-Fi, Network, VPN and Sound panes and
  automatic brightness need them.
- A Secret Service for browsers and Electron apps: the NixOS module enables
  gnome-keyring as a default. The login password unlocks it at the login
  screen, and the lock screen unlocks it again if something locked it. To use
  another provider (KeePassXC), set `services.gnome.gnome-keyring.enable = false`.
- The gtk, Hyprland and GNOME desktop portals. GNOME's answers only the
  Settings portal (`xdg.portal.config.hyprland`), because it carries the
  accent colour libadwaita apps read.
- udisks2 and gvfs, for USB drives, phones (MTP), Trash and network shares
  in Nautilus. The NixOS module enables them as a default.
- power-profiles-daemon, for Low Power Mode in Battery settings (the
  toggle hides without it). The NixOS module enables it as a default
  unless TLP or auto-cpufreq is on; TuneD's power-profiles-daemon support
  also works.
- CUPS (on localhost only) and Avahi, so apps can print and network printers
  are found. The NixOS module enables both as a default. Avahi answers
  mDNS on the network (UDP 5353); set `services.avahi.enable = false` to
  turn discovery off. System Settings > Printers lists the queues, sets
  the default, pauses, prints a test page, cancels jobs and adds or removes
  printers (driverless, IPP Everywhere); pausing, adding and removing need a
  CUPS administrator (NixOS: the `wheel` or `lpadmin` group). More options are
  at http://localhost:631.
- "As a default" above means one step weaker than `mkDefault`
  (`mkOverride 1100`): your own setting wins, even your own `mkDefault`.
- The default cursor, apple-cursor, is unfree. Allow it, even with
  `appearance.enable = false`: the NixOS module installs it for the login
  screen.

  ```nix
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "apple_cursor" ];
  ```

## Install

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    orchard = {
      url = "github:mjallen18/orchard";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };
}
```

A minimal setup with both modules:

```nix
nixosConfigurations.laptop = nixpkgs.lib.nixosSystem {
  system = "x86_64-linux";
  modules = [
    home-manager.nixosModules.home-manager
    orchard.nixosModules.default
    (
      { lib, ... }:
      {
        programs.orchard = {
          enable = true;
          user = "alice";
          displayName = "Alice";
        };
        nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "apple_cursor" ];
        users.users.alice.isNormalUser = true;

        home-manager.useGlobalPkgs = true; # so the unfree predicate applies to the user's packages
        home-manager.sharedModules = [ orchard.homeManagerModules.default ];
        home-manager.users.alice = {
          programs.orchard.enable = true;
          home.stateVersion = "25.05";
          # ...your usual home-manager config
        };
      }
    )
  ];
};
```

The home-manager module needs the NixOS module (it reads the generated shell
configuration from it); without it you get an assertion explaining that. The
NixOS module warns if its user has not enabled the home-manager half.

Settings are machine-wide: the login and lock screens and "Log Out …" show
`programs.orchard.user` (multiple users are out of scope).

The keyboard layout of the session and the login screen comes from NixOS's
`services.xserver.xkb` (`layout`, `variant`, `options`), so a password typed at
the greeter uses the same layout as the desktop.

## Options

NixOS (`programs.orchard.*`):

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the session (greetd, UWSM, Quickshell, system packages). |
| `user` | required | Login user the greeter and lock screen are for. |
| `displayName` | `""` | Name shown on the greeter and lock screen. |
| `lock.fingerprint` | `services.fprintd.enable` | A fingerprint unlocks the lock screen as well as the password. It runs as a second PAM conversation (`orchard-lock-fingerprint`, only `pam_fprintd`), so typing a password never waits for a finger; it does not unlock the keyring. Needed even where fingerprint auth is off for services by default (Aurora). |
| `monitors` | one rule: preferred mode, auto position, scale 1 | Monitor rules for the session's and the greeter's Hyprland configs (list of attrsets). |
| `notch` | `null` | Notch geometry for the menu bar, or null: `output`, and `left` / `right`, the x-coordinates (logical px from the output's left edge) where the notch starts and ends. |
| `wallpaper` | `null` | Local image for the login screen and the default for the home-manager `wallpaper`; when set, nothing is fetched from Bing. Use a Nix path literal (copied to the store) or a world-readable file: the login screen runs as greetd's `greeter` user. |
| `greeter.enable` | `true` | Run the Quickshell login screen under greetd. |
| `vpn.nebula.withoutPassword` | `true` | Let `user`, in the active local session, start and stop the configured `services.nebula.networks` from System Settings > VPN without a password. When false, each toggle asks for an administrator password. |
| `bluetooth.pairingAgent` | `true` | Install the shell's BlueZ pairing agent, so devices that need a PIN or passkey pair from System Settings > Bluetooth. It replaces blueman-applet's own agent. |
| `pinentry.enable` | `true` | YubiKey PINs and key passphrases (gpg-agent, yubikey-agent) show as an Orchard dialog: orchard-pinentry becomes the default `programs.gnupg.agent.pinentryPackage` and home-manager's `services.gpg-agent.pinentry.package`. An explicit setting of either wins. Outside the Orchard session it hands the prompt to `pinentry.fallback` (`pinentry-gnome3`). |
| `polkitAgent.enable` | `true` | The shell is the session's polkit agent: apps that need an administrator (the App Store, GNOME Disks, `run0`) ask in an Orchard sheet instead of hyprpolkitagent. It runs the `polkit-1` PAM stack as one conversation, so where that tries Touch ID, a security key or a fingerprint first, the sheet waits for that before the password field takes input. `false` runs hyprpolkitagent as before. |
| `extraUsers` | `[ ]` | More accounts for the login screen (`[{ name, displayName }]`). With any, it opens on a row of accounts like the macOS login window: pick one, then type its password. Each needs its own home-manager `programs.orchard`. |
| `appStore.enable` | `false` | Flatpak with the Flathub remote, for an App Store. Each user who wants it sets home-manager's `programs.orchard.appStore.enable`, which installs Bazaar (a GTK 4 Flathub store) shown as "App Store" with the Mac App Store icon; Spotlight finds it as "App Store". Installing system-wide asks for an administrator password. |
| `localsearch.enable` | `true` | Spotlight/Nautilus file index (localsearch), started at login. |
| `hyprlandMinimizePatch` | `true` | Patch Hyprland so an app's own minimise button parks the window like Cmd+M (stock Hyprland ignores the request). Hyprland is then built locally rather than fetched from the binary cache. The patch is tested only against Orchard's own nixpkgs pin: if a newer Hyprland in your nixpkgs fails to build with it, set this to `false`. Applies only to the default `programs.hyprland.package`. |
| `quickshellPackage` | `pkgs.quickshell` | Quickshell package (>= 0.3). |
| `statusIcons.package` | `pkgs.adwaita-icon-theme` | Icon theme the status icons are resolved from. |
| `statusIcons.name` | `"Adwaita"` | Icon theme name inside the package. `Inherits=` is not followed; use `overrides` for slots only a parent theme has. |
| `statusIcons.overrides` | `{ }` | Per-slot icon files replacing the theme's. |
| `logo` | NixOS snowflake SVG | SVG shown in place of the Apple logo in the menu bar. |

home-manager (`programs.orchard.*`):

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the session for this user. |
| `windowBars.enable` | `false` | Title bars on windows that draw none (X11 apps), from the hyprbars plugin: minimise / maximise / close on the `appearance.buttons` side, drag the bar to move the window, double-click to maximise. Wayland windows keep their own header bars. Exclude a window with `["hyprbars:no_bar"] = true` in a `hl.window_rule` in `hyprland.extraConfig`, inside `if hl.plugin.hyprbars then ... end`: Hyprland loads the plugin after the first parse. |
| `keybindings` | `"super"` | `super`: physical Super is Cmd. `toshy`: Toshy rewrites Cmd chords to Super+Alt+Ctrl+key. `windows`: Windows-style shortcuts (below). |
| `terminal` | `"ghostty"` | Terminal command the Hyprland binds launch. Ghostty is installed and configured only when this command runs it; install any other terminal yourself. |
| `hyprland.extraConfig` | `""` | Lua appended to the generated `hyprland.lua`. |
| `idle.dimAfter` | `270` | Seconds idle before the display dims to 10% (restored on activity); null for never. A default: System Settings > Battery can override it. |
| `idle.lockAfter` | `300` | Seconds idle before the screen locks; null for never. A default: System Settings > Battery can override it. |
| `idle.displayOffAfter` | `305` | Seconds idle before the display turns off (on again at the next input); null for never. A default: System Settings > Battery can override it. |
| `wallpaper` | the NixOS `wallpaper` | Wallpaper file. When null, the Bing picture of the day is fetched. Use a Nix path literal (copied to the store) or a world-readable file; the login screen runs as greetd's `greeter` user. |
| `appearance.enable` | `true` | macOS look for apps: WhiteSur GTK/Qt/icons, Apple cursor, Ghostty, fonts. The shell applies it (see Settings), so home-manager's GTK theme, icon, cursor and font settings, `gtk-4.0/gtk.css`, the qtct and Kvantum configs, and Stylix's GTK, GNOME, Qt and KDE targets are switched off. |
| `appearance.mode` | `"dark"` | `"light"`, `"dark"` or `"auto"` (light from `auto.light` until `auto.dark`): the shell's own surfaces (menus, Control Centre, Spotlight, notifications, System Settings, the lock screen's notification and media cards; the login screen and what sits on the wallpaper stay as they are, as on macOS) and, with `enable`, WhiteSur GTK, Qt and icons and Ghostty's colours. The menu bar and Dock follow the wallpaper in either mode. Like the other `appearance` options but `enable` and the packages, a default System Settings > Appearance can override. |
| `appearance.auto.light` | `"07:00"` | With `mode = "auto"`, when light mode starts (`HH:MM`, local time). |
| `appearance.auto.dark` | `"19:00"` | With `mode = "auto"`, when dark mode starts. A light span may cross midnight; equal times mean always dark. |
| `appearance.accent` | `"blue"` | Accent colour of the shell and, with `enable`, of apps: WhiteSur's matching GTK and icon variants (the folders take it), and libadwaita's own accent (graphite is its slate) through GNOME's settings portal. Choices: `"blue"`, `"purple"`, `"pink"`, `"red"`, `"orange"`, `"yellow"`, `"green"` or `"graphite"`. |
| `appearance.cursor.style` | `"black"` | Apple cursor colour, `"black"` or `"white"`. |
| `appearance.cursor.size` | `24` | Cursor size in pixels (16–64). |
| `appearance.buttons` | `"left"` | Side of GTK title bars the window buttons sit on, `"left"` or `"right"`. |
| `appearance.fonts.size` | `11` | UI and monospace font size in points (8–20). |
| `appearance.fonts.sans` | `"Inter"` | UI font family name. |
| `appearance.fonts.sansPackage` | `pkgs.inter` | Package providing the UI font. |
| `appearance.fonts.monospace` | `"JetBrainsMono NFM"` | Monospace font family name. |
| `appearance.fonts.monospacePackage` | `pkgs.nerd-fonts.jetbrains-mono` | Package providing the monospace font. |
| `lockedSettings` | `[ ]` | Settings keys or `prefix.*` patterns (the names in `~/.config/orchard/defaults.json`, such as `idle.*`) that System Settings can't change: overrides are ignored and the controls are disabled ("Set by your administrator"). |
| `firefox.profiles` | `[ ]` | Firefox profile directories (relative to home) that get the WhiteSur theme. |
| `localsearch.directories` | documents, downloads, desktop, pictures, music, videos | Directories LocalSearch indexes recursively for Spotlight file results. |
| `appStore.enable` | `false` | The App Store (Bazaar, shown as "App Store") for this user. Needs the NixOS `appStore.enable`. |
| `nightShift.enable` | `true` | Night Shift: runs hyprsunset and puts its button on Control Centre's Display card. |
| `nightShift.temperature` | `4000` | Colour temperature (kelvin, 1000–6500) while Night Shift is on; lower is warmer. A default: System Settings > Displays can override it. |
| `nightShift.schedule` | `null` | `{ from = "22:00"; to = "07:00"; }` turns Night Shift on and off at those local times. A default: System Settings > Displays can override it. |
| `notifications.banners` | `true` | Show banners for new notifications. Off keeps them in Notification Centre only; critical ones always show. A default: System Settings > Notifications can override it. |
| `notifications.bannerSeconds` | `5` | Seconds a banner stays (2–30), unless the app asks for less. A default System Settings can override. |
| `notifications.muted` | `[ ]` | Apps whose banners are off, by desktop entry (or the name they send); their notifications still reach Notification Centre. A default System Settings can override. |
| `focus.schedule` | `null` | `{ from = "22:00"; to = "07:00"; }` turns Focus (Do Not Disturb) on at those local times. A default System Settings > Notifications can override. |
| `display.autoBrightness` | `false` | Automatic brightness from the ambient light sensor. A default: System Settings can override it (see Settings). |
| `keyboard.autoBacklight` | `false` | Light the keyboard in low light. A default, like the next ten. |
| `keyboard.repeatRate` | `25` | Key repeats per second (5–60). |
| `keyboard.repeatDelay` | `600` | Milliseconds held before a key repeats (150–1500). |
| `pointer.speed` | `0` | Pointer tracking speed, -1 to 1 (Hyprland's `sensitivity`), for trackpads and mice. |
| `trackpad.tapToClick` | `true` | A tap on the trackpad clicks. |
| `trackpad.naturalScroll` | `true` | Trackpad content follows the fingers. |
| `mouse.naturalScroll` | `false` | Natural scrolling for mice. |
| `clock.hour24` | `false` | The menu-bar clock in 24-hour time. A default System Settings > Date & Time can override. |
| `clock.showWeekday` | `true` | The day of the week in the menu-bar clock. |
| `clock.showDate` | `true` | The month and day in the menu-bar clock. |
| `clock.showSeconds` | `false` | Seconds in the menu-bar clock. |
| `region.firstWeekday` | `"auto"` | First day of the week in Notification Centre's calendar: `"auto"` (the system locale's), `"sunday"`, `"monday"` or `"saturday"`. A default System Settings > Language & Region can override. |
| `hotCorners.topLeft` / `topRight` / `bottomLeft` / `bottomRight` | `"none"` | What resting the pointer in that screen corner does: `"none"`, `"missioncontrol"`, `"notifications"`, `"spotlight"`, `"screenshot"` (the toolbar) or `"lock"`. Also set in System Settings > Desktop & Dock. |
| `clipboard.history` | `false` | Keep what is copied (text and images) for Spotlight: type `clip` or `clipboard` and a space, then words to filter; Return copies the entry back. Off by default because it records everything copied, passwords included. |
| `screenshot.location` | `"pictures"` | Where screenshots go: `"pictures"` (`~/Pictures/Screenshots`), `"desktop"`, `"documents"` or `"clipboard"` (nothing is saved). Recordings use the same folder (Videos for `"clipboard"`). A default the screenshot toolbar's Options can override. |
| `screenshot.delay` | `0` | Seconds to wait before a screenshot or recording starts (0–30), after the selection. |
| `screenshot.pointer` | `false` | Include the mouse pointer in screenshots. |
| `dock.pins` | Nautilus, Firefox, Ghostty, VSCodium, Vesktop, Claude, Thunderbird | Desktop entry ids pinned to the Dock, left to right. |
| `dock.magnify` | `false` | Magnify Dock icons under the pointer. |
| `dock.autohide` | `false` | Hide the Dock until the pointer reaches the bottom edge. |
| `dock.iconSize` | `48` | Dock icon size in logical pixels (32–80). |
| `apps.enable` | `false` | Installs Orchard's app set (Loupe, Papers, Text Editor, Calculator, Resources, Disks, File Roller) and makes them and Nautilus the defaults for their file types. home-manager then owns `~/.config/mimeapps.list`: move an existing one aside first, or activation stops. Off, Orchard sets no file associations. |

## Keybindings

Physical shortcuts per `keybindings` mode. In `super` mode the Super key is
Cmd. In `toshy` mode, Cmd and Option are the keys Toshy maps to them, and the
Toshy keymap rewrites each shortcut into a chord only the generated
`hyprland.lua` binds (see `shell/toshy/hyprland-slice.py`).

| Action | `super` | `toshy` |
| --- | --- | --- |
| Close window | Super+W | Cmd+W (the app's own Ctrl+W: closes a tab or the window) |
| Quit the front app (close all its windows) | Super+Q | Cmd+Q |
| Minimise window | Super+M | Cmd+M |
| Hide the app's windows | Super+H | Cmd+H |
| Bring minimised/hidden windows back | Super+Ctrl+H | Cmd+Option+H |
| Fullscreen (bar hidden) | Super+Ctrl+F | Ctrl+Cmd+F |
| Zoom (maximised, bar visible) | Super+Ctrl+Z | Ctrl+Cmd+Z |
| Lock screen | Super+Ctrl+Q | Ctrl+Cmd+Q |
| Force Quit Applications | Super+Alt+Esc | Cmd+Option+Esc |
| Snap window to left / right half | Super+Ctrl+Left / Right | Ctrl+Cmd+Left / Right |
| App switcher, next | Super+Tab | Cmd+Tab |
| App switcher, previous | Super+Shift+Tab, Super+Ctrl+Tab | Cmd+Shift+Tab |
| Next / previous window of the front app | Super+\` / Super+Shift+\` | Cmd+\` / Cmd+Shift+\` |
| Spotlight | Super+Space | Cmd+Space |
| Clipboard history (Spotlight) | Super+Ctrl+V | Ctrl+Cmd+V |
| Mission Control | F3, Ctrl+Up, three-finger swipe up | F3, Ctrl+Up, three-finger swipe up |
| Previous / next Space | Super+Alt+Left / Right | Ctrl+Left / Right |
| Desktop 1–9 | Super+Alt+1–9 | Ctrl+1–9 |
| Take the front window to the previous / next Space | Super+Alt+Shift+Left / Right | Ctrl+Option+Left / Right |
| Take the front window to Desktop 1–9 | Super+Alt+Shift+1–9 | Ctrl+Option+1–9 |
| Screenshot, full screen | Super+Shift+3 | Cmd+Shift+3 |
| Screenshot, region | Super+Shift+4 | Cmd+Shift+4 |
| Screenshot and recording toolbar | Super+Shift+5 | Cmd+Shift+5 |
| Terminal | Super+Return | Ctrl+Return in GUI windows (see below) |
| Move / resize a window | Alt+drag / Alt+right-drag | Option+drag / Option+right-drag |

In `toshy` mode, Super+Space, Super+Return, Super+Shift+3 and Super+Shift+4
are also bound so Spotlight, a terminal and screenshots work when Toshy is not
running. While Toshy runs, those chords come from physical Ctrl in GUI
windows (Toshy turns Ctrl into Super there), so the terminal is Ctrl+Return.

In `toshy` mode Alt+F4 also closes the front window, as GNOME and Plasma do;
Toshy sends it to close some dialogs.

### `windows` mode

For a PC keyboard, where Ctrl stays the apps' modifier and no Toshy is
involved. The Mac chords above are parked on a four-modifier chord nobody
presses.

| Action | Keys |
| --- | --- |
| App switcher, next / previous | Alt+Tab / Alt+Shift+Tab |
| Next / previous window of the front app | Alt+\` / Alt+Shift+\` |
| Close window | Alt+F4 |
| Mission Control | Win+Tab, F3, three-finger swipe up |
| Spotlight | Win+S |
| Lock screen | Win+L |
| Force Quit Applications | Ctrl+Shift+Esc |
| Snap window to left / right half | Win+Left / Right |
| Zoom (maximised, bar visible) / fullscreen | Win+Up / Win+Shift+Up |
| Minimise window | Win+Down, Win+M |
| Bring minimised/hidden windows back | Win+Shift+M |
| Previous / next Space | Win+Ctrl+Left / Right |
| Desktop 1–9 | Win+Ctrl+1–9 |
| Take the front window to the previous / next Space, or Desktop 1–9 | Win+Ctrl+Shift+Left / Right, 1–9 |
| Screenshot, full screen / region | Print / Win+Shift+S |
| Terminal | Ctrl+Alt+T |
| Move / resize a window | Alt+drag / Alt+right-drag |

Maximising (the green button, Zoom, a bar double-click, an app's own button)
fills the area below the menu bar as an ordinary floating window and gives the
old size back when toggled. Hyprland's own maximised state is drawn below
every floating window, so a maximised window could never be clicked to the
front of a floating one.

New windows open centred at a default size; one that would land exactly on
another window of its Space cascades down and to the right, as on macOS,
starting again at the top-left once it would run past the Dock.

Spaces are the desktops in Mission Control's Spaces bar, in its order; the
keys don't wrap around at the first or last one, and taking a window along
switches to that Space too. `super` mode uses Super+Alt instead of macOS's
Ctrl because in Linux apps Ctrl+arrows move by word and Ctrl+1–9 pick tabs.

Screenshots go to `~/Pictures/Screenshots` and the clipboard. The toolbar
(Cmd+Shift+5) adds a window capture, screen recordings (whole screen or a
selection, H.264 in a Matroska file), a timer, the place to save to and the
pointer; its Options are the `screenshot.*` settings. While a recording runs a
stop button sits in the menu bar. `orchard-screenshot full|area|window|
record-full|record-area|record-stop [--delay N] [--to pictures|desktop|
documents|clipboard] [--pointer]` does the same from a terminal.

The volume, display brightness and keyboard backlight keys work in both
modes, also on the lock screen, and show an overlay.

Force Quit Applications is also in the Apple menu. It lists the running
apps; after a confirmation the chosen app gets SIGTERM, and SIGKILL if its
windows are still open 3 seconds later.

## Settings

Settings changed in System Settings (wallpaper, automatic brightness, the
keyboard backlight in low light, the Dock, key repeat, tracking speed,
scrolling, light/dark mode, the accent and the app appearance) are overrides on top of defaults:

- `~/.config/orchard/defaults.json` holds the defaults. home-manager writes
  it from the options below (`wallpaper`, `display.*`, `keyboard.*`,
  `pointer.*`, `trackpad.*`, `mouse.*`, `dock.*`, and `appearance.*` but
  `enable` and the font packages); without home-manager, write it by hand. Missing keys fall back
  to `/etc/xdg/orchard/defaults.json`, then to the shell's built-in ones.
- `~/.config/orchard/overrides.json` holds what System Settings changed.
  An override is dropped once the default it replaced changes, so a new
  default always takes effect.

From a terminal: `qs ipc call preferences get dock.magnify`,
`qs ipc call preferences set dock.iconSize 56` (values are JSON),
`qs ipc call preferences reset dock.iconSize`, and
`qs ipc call preferences exportNix`, which prints the overrides as a
`programs.orchard` block. System Settings > General > Export to Nix (or
`saveExport`) saves that block to `~/.config/orchard/overrides.nix` and
copies it; once it is in your configuration and rebuilt, the overrides
match the new defaults and are dropped. Key repeat, tracking speed and scrolling are
Hyprland input options: the shell applies them at start, on change and
after `hyprctl reload`. The shell follows light, dark and Auto itself. The appearance keys are applied to apps by `orchard-theme`,
which writes the GNOME interface keys in dconf, `gtk-4.0/gtk.css` (WhiteSur's
GTK 4 stylesheet, unpacked from its gresource so libadwaita apps get it too), the
qtct and Kvantum configs, Ghostty's font include and the cursor; GTK apps,
libadwaita and Ghostty follow at once, Qt apps when they next start. The first start moves the old settings over from
`~/.local/state/orchard/desktop.json` and `dock.json`. See
[docs/settings-model.md](docs/settings-model.md).

## Night Shift

Night Shift warms the display colours with hyprsunset. The round button at
the end of Control Centre's Display slider switches it; with
`nightShift.schedule` set, it also turns on and off at those times, and the
button overrides the schedule until the next one. System Settings > Displays sets the temperature and the schedule (writing them for hyprsunset, which restarts when the schedule changes). The button needs a display
with a backlight (the Display slider); without one, use the schedule or
`orchard-nightshift on|off`. Without a schedule, the button's choice is kept across logins (and hyprsunset restarts); with one, hyprsunset's profiles decide at start.

## Idle

After 4½ minutes without input the display dims, at 5 minutes the screen
locks, and a few seconds later the display turns off; any input brings it
back on the lock screen. The screen also locks before the computer sleeps.
Apps that hold an idle inhibitor (video playback, presentations) postpone
all three. Change or disable each step with the `idle.*` options, or in System Settings > Battery (which restarts hypridle). If the
lock screen crashes, it starts again and takes the lock back (up to five
times in a row); the session stays locked meanwhile.

On battery, a Low Battery notification appears at 10% and again, as a
critical one, at 5%; plugging in resets both.

## Toshy

[Toshy](https://github.com/RedBearAK/toshy) is not packaged here; install it
separately. With `keybindings = "toshy"`, home-manager activation splices the
Hyprland keymap into `~/.config/toshy/toshy_config.py` between its own
markers (idempotent, safe across Toshy upgrades). If that file does not exist
yet it is skipped silently; switch again after installing Toshy.

## Privacy

With no wallpaper set (the default) the desktop, lock screen and login screen
show Bing's picture of the day, downloaded from Microsoft's servers. Set the
NixOS `programs.orchard.wallpaper` to a local file to avoid any network
request; it is also the home-manager `wallpaper` default. Setting only the
home-manager `wallpaper` leaves the login screen fetching from Bing.

A dot after the Control Centre button shows an app is using the microphone
(orange), a camera (green) or sharing the screen (purple), as on macOS. It
comes from PipeWire, so a camera an app opens directly through
`/dev/video*` doesn't show.

System Settings > Privacy & Security shows the same, with the apps' names, and
read-only facts about the machine: disk encryption (LUKS), the firewall
(NixOS's `firewall.service`), when the screen locks, and enrolled
fingerprints. It also lists the answers apps got when a desktop portal asked
for the camera, microphone, location, screen capture or background activity
(the portal permission store, so mainly sandboxed apps), and Remove forgets
one so the portal asks again. It changes nothing else: there is no switch
that turns a device off.

## Icons

Status and app icons come from the icon theme you configure (Adwaita by
default, WhiteSur for apps) and are resolved at build time; none are vendored,
and each theme keeps its own licence. Fifteen icons shipped here are CC0:
`control-centre.svg`, `lock.svg`, `screenshot.svg`, `gear.svg`,
`appearance.svg`, `dock.svg`, `keyboard.svg`, `trackpad.svg`, `bell.svg`,
`caffeine.svg`, `night-shift.svg`, `printer.svg`, `clock.svg`, `globe.svg` and `shield.svg`.

## Disclaimer

Not affiliated with, endorsed by or sponsored by Apple Inc. macOS is a
trademark of Apple Inc.
