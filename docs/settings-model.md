# Settings model

Status: agreed with Matt on 2026-12-13. Versions 1 (steps 1–5: the Keyboard, Trackpad and Appearance panes) and 2 (service-route keys and locked keys) are built.

Orchard has one store for user settings. Nix or a hand-written file sets the
defaults. Changes made in System Settings override them. An export turns the
overrides back into Nix.

## Today

- Runtime choices are spread over `desktop.json`, `dock.json` and
  `focus.json` in `~/.local/state/orchard`. Each service has its own copy of
  the same FileView load/save code.
- Nix values reach the shell three ways: the generated `Settings` QML
  singleton, environment variables (`ORCHARD_WALLPAPER`), and config files
  baked at build time (`hyprland.lua`, hypridle, hyprsunset).
- Only the wallpaper explicitly overrides Nix.

## Files

| File | Written by | Holds |
| --- | --- | --- |
| `$XDG_CONFIG_HOME/orchard/defaults.json` | home-manager, or by hand | Default values and `locked` patterns |
| `/etc/xdg/orchard/defaults.json` | the system, by hand | Keys the user's file doesn't set |
| `$XDG_CONFIG_HOME/orchard/overrides.json` | the shell only | Values changed in System Settings |

```json
// defaults.json: every key optional
{ "version": 1, "values": { "dock.magnify": true }, "locked": [] }

// overrides.json
{ "version": 1, "values": { "dock.magnify": { "value": false, "over": true } } }
```

The home-manager module generates `defaults.json` from
`programs.orchard.*` options. Anyone without Nix writes their own, or none
at all: the shell's built-in defaults then apply.

Learned values and toggles stay outside the model, in
`~/.local/state/orchard`. That covers the brightness offset, the keyboard
backlight level, Focus, notifications and recents. They are state, not
preferences, and exporting them to Nix would make no sense.

## Resolving a value

Effective value = override, else the default from `defaults.json`, else the
shell's built-in default.

Each override records `over`: the default that was in effect when it was
set. On load, an override whose `over` no longer equals the current default
is dropped, and the file is rewritten. A changed Nix value is the newer
decision, so it wins. Night Shift's button already behaves this way: it
overrides the schedule only until the next switch time.

Setting a key back to the current default removes its override. "Reset" in
a pane does the same.

## Keys and schema

Keys are dotted names grouped by pane, such as `dock.magnify`,
`input.repeatRate` and `trackpad.naturalScroll`.

`shell/qml/lib/prefs.js` holds the schema: for each key its type, built-in
default, apply route, and the Nix option it exports to (if any). The shell
needs this without Nix, for validation and reset. The Nix options mirror it.
An eval check fails if their key sets or defaults differ.

Apply routes:

- **shell**: QML binds to the value directly (Dock, wallpaper).
- **compositor**: the shell calls the `orchard` Lua table through
  HyprActions when the value loads or changes. Before the shell starts,
  Hyprland runs with the Nix values baked into `hyprland.lua`. This route
  covers keyboard repeat, trackpad and pointer settings.
  `orchard.set_input` takes only whitelisted input options, and the shell
  applies every compositor key again after each config reload.
- **theme**: the app look (programs.orchard.appearance). The shell runs
  `orchard-theme` (lib/themeCmd.nix) with every theme key at start, on a
  change and after a config reload. It writes the GNOME interface keys in
  dconf, GTK 4's gtk.css, the qtct and Kvantum configs, Ghostty's font
  include and the cursor, so home-manager writes none of them: an
  activation would put the Nix values back over an override.
- **service**: a daemon has to reload its own config: the idle timers
  (`idle.*`, hypridle) and Night Shift's temperature and schedule
  (`nightShift.*`, hyprsunset). The shell runs `orchard-services`
  (lib/serviceCmd.nix) with the resolved values at start and, 800 ms after a
  change, for the service whose key changed. It writes
  `~/.local/state/orchard/idle` or `nightshift` and restarts the unit
  (`try-restart`) only when the file's content changed. The units'
  `ExecStart` are wrappers (`orchard-hypridle`, `orchard-hyprsunset`) that
  render the daemon's config from that file at every start, and from the
  Nix values when there is none; so a daemon that starts before the shell
  (or after a rebuild) never runs a stale config or a garbage-collected
  store path. A timer of 0 is "never" (`null` in Nix). Night Shift's
  schedule is the keys `nightShift.schedule` (on or off), `.from` and `.to`,
  exported together as the option's attrset or `null`. A temperature change
  alone doesn't restart hyprsunset: if Night Shift is on, it is applied
  with `hyprctl hyprsunset temperature`.
  The button's on or off is state, not a key: `orchard-nightshift` keeps it
  in `~/.local/state/orchard/nightshift-on`, which `orchard-hyprsunset` reads
  at start. It is kept only without a schedule.

## Shell API

A `Preferences` service (`services/Preferences.qml`) is instantiated in
`shell.qml` and `lock.qml`. It watches the overrides and defaults files, so the two
processes stay in sync. A watch follows a symlink to its target, so a
`defaults.json` that is repointed (a home-manager switch) is also re-read every
15 seconds.

- `value(key)`, `set(key, v)`, `reset(key)`, `isOverridden(key)`,
  `isLocked(key)`
- `settingChanged(key)` signal
- `exportNix()`, which returns the snippet below, and `saveExport()`, which
  saves and copies it
- IPC target `preferences`: `get`, `set`, `reset`, `exportNix`, `saveExport`

All logic that doesn't touch QML types goes in `lib/prefs.js` and is unit
tested: merging, dropping stale overrides, type checks, migration and export.

The existing `Settings` singleton holds per-machine facts from the NixOS
module (login user, notch, Nebula networks), not preferences. It is renamed
`Machine` so the two aren't confused.

## Export

"Export to Nix" in the General pane copies a snippet and saves it to
`~/.config/orchard/overrides.nix`:

```nix
programs.orchard = {
  dock.magnify = false;
  input.repeatRate = 40;
};
# Not in Nix (runtime only): dock.pins
```

After a rebuild, the new defaults equal the overrides' values. Resolving
then drops those overrides as redundant, so no clean-up step is needed.

## Locked keys

`defaults.json` lists `locked` key patterns (`"idle.*"`, or an exact key).
The Nix side is `programs.orchard.lockedSettings`. A locked key ignores
its override (resolving drops it from `overrides.json`), `set` and `reset`
refuse it, and its row in System Settings is disabled with "Set by your
administrator". Patterns from `/etc/xdg/orchard/defaults.json` add to the
user's. This is not a security boundary: whoever can write
`~/.config/orchard/defaults.json` can unlock it.

## Version 1

1. `lib/prefs.js` and its tests, the `Preferences` service, the IPC target,
   and the rename of `Settings` to `Machine`.
2. Move the existing preferences to the new keys:
   - wallpaper, automatic brightness and keyboard backlight in low light
     (from `desktop.json`)
   - pins, magnification, auto-hide and icon size (from `dock.json`)

   The first run converts the old files. The learned values stay in
   `desktop.json`.
3. home-manager options for those keys, plus `defaults.json` generation. The
   wallpaper keeps its existing option `programs.orchard.wallpaper`. The new
   options are additions; no existing option name or default changes.
4. Export.
5. Then the panes, each adding its own keys: Keyboard and Trackpad
   (compositor route), then Appearance.

## Version 2

1. The service route: `idle.*` and `nightShift.*` keys, `orchard-services`
   and the two wrappers, a `ServiceSettings` service.
2. System Settings: the idle timers in Battery (Screen), and Night Shift's
   schedule and temperature in Displays.
3. Locked keys: `lockedSettings`, enforcement in `resolve`/`set`/`reset`,
   disabled rows.

## Notifications and Focus

Plain shell-route keys that the shell's own services read as they change:
`notifications.banners` (off keeps new notifications in Notification Centre
only), `notifications.bannerSeconds` (2-30, how long a banner stays unless the
app asks for less), `notifications.muted` (apps whose banners are off, by
desktop entry, or by the name sent when there is none) and Focus's schedule,
`focus.schedule` (on or off), `.from` and `.to`, one nullable attrset in Nix
like Night Shift's. Critical notifications show through all of them, as they
do through Focus. A scheduled Focus is on inside its window; switching it off
from Control Centre or System Settings holds it off until that window ends.
System Settings > Notifications lists an app once it has sent a notification.

## Tests

- Unit (`tst_prefs`): resolution order, a stale override dropped when its
  default changes, type rejection, migration of the old files, export text.
- Eval: Nix option defaults equal the schema defaults; `defaults.json`
  contains exactly the values set.
- vm-session:
  - set a key over IPC and check that `overrides.json` and the Dock follow
  - swap in a `defaults.json` with a different default and check that the
    override is dropped
  - restart the shell and check that the value persists
- Version 2: `tst_prefs` covers locks, service calls and the export of the
  timers and the schedule. The `service-cmds` check runs both wrappers and
  `orchard-services` against temporary state files (what they render, 0 as
  never, a bad value refused) and checks `lockedSettings` in `defaults.json`.
  The vm-session subtest "idle timers and Night Shift reach their daemons,
  locked keys refuse" covers the real daemons: a changed timer or schedule
  restarts hypridle or hyprsunset with the new config, a temperature change
  alone doesn't, and a locked key drops its override and refuses `set`. A
  new `defaults.json` is read at the shell's start (the test restarts it).
