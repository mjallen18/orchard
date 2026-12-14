# The "service" route of the settings model (docs/settings-model.md): daemons
# that read their config only at start. Their timers and schedule are
# System Settings keys, so the unit's ExecStart is a wrapper that renders
# the config at each start from the shell's state file (falling back to the
# Nix values when there is none), and orchard-services is what the shell
# runs to write that file and restart the unit when it changed.
#
#   orchard-services idle DIM LOCK OFF          seconds; 0 = never
#   orchard-services nightshift TEMP FROM TO    kelvin, HH:MM; "-" = no schedule
#
# The files are $XDG_STATE_HOME/orchard/idle and .../nightshift, and
# .../nightshift-on when the Night Shift button was left on. The
# wrappers (and so the daemons) still start before the shell does, with the
# last values the shell wrote; the shell writes them again at its own start.
{
  lib,
  pkgs,
  hypridle,
  hyprsunset,
  hyprctl,
  # hypridle's `general` section and its three listeners, as attrsets:
  # { general = {...}; dim = {...}; lock = {...}; off = {...}; }
  idle,
  # The Nix values, "DIM LOCK OFF" and "TEMP FROM TO".
  idleDefault,
  nightDefault,
}:
let
  state = ''"''${XDG_STATE_HOME:-$HOME/.local/state}/orchard"'';
  conf = attrs: lib.hm.generators.toHyprconf { inherit attrs; };
  # One listener per file, its timeout left to the wrapper.
  block =
    name:
    pkgs.writeText "orchard-idle-${name}" (conf {
      listener = [ ({ timeout = "@T@"; } // idle.${name}) ];
    });
  general = pkgs.writeText "orchard-idle-general" (conf {
    inherit (idle) general;
  });
  path = lib.makeBinPath [
    pkgs.coreutils
    pkgs.gnused
    pkgs.systemd
  ];

  nightshift = pkgs.writeShellScriptBin "orchard-nightshift" ''
    export PATH=${path}:$PATH
    # on | off | status (prints on or off; fails without hyprsunset)
    temp() {
      read -r t _ < ${state}/nightshift 2>/dev/null || t=
      case $t in "" | *[!0-9]*) t=''${NIGHT_DEFAULT%% *} ;; esac
      echo "$t"
    }
    NIGHT_DEFAULT="${nightDefault}"
    # The button's choice survives a restart of hyprsunset and a new login
    # (orchard-hyprsunset reads it), but only without a schedule: with one,
    # hyprsunset's profiles decide what applies at start.
    persist() {
      set -- "$1" ${nightDefault}
      if [ -r ${state}/nightshift ]; then
        read -r a b c < ${state}/nightshift || true
        case "$a" in "" | *[!0-9]*) ;; *) set -- "$1" "$a" "$b" "$c" ;; esac
      fi
      [ "$3" = - ] || return 0
      mkdir -p ${state}
      if [ "$1" = on ]; then : > ${state}/nightshift-on; else rm -f ${state}/nightshift-on; fi
    }
    case "''${1:-}" in
      on) persist on; exec ${hyprctl} hyprsunset temperature "$(temp)" ;;
      off) persist off; exec ${hyprctl} hyprsunset identity ;;
      status)
        case "$(${hyprctl} hyprsunset identity get 2>/dev/null)" in
          false) echo on ;;
          true) echo off ;;
          *) exit 1 ;;
        esac ;;
      *) echo "usage: orchard-nightshift on|off|status" >&2; exit 2 ;;
    esac
  '';
in
{
  inherit nightshift;

  # hypridle's ExecStart.
  hypridle = pkgs.writeShellScript "orchard-hypridle" ''
    export PATH=${path}:$PATH
    set -- ${idleDefault}
    if [ -r ${state}/idle ]; then
      read -r a b c < ${state}/idle || true
      case "$a$b$c" in "" | *[!0-9\ ]*) ;; *) set -- "$a" "$b" "$c" ;; esac
    fi
    dir=''${XDG_RUNTIME_DIR:-/tmp}/orchard
    mkdir -p "$dir"
    {
      cat ${general}
      [ "$1" -gt 0 ] && sed "s/@T@/$1/" ${block "dim"}
      [ "$2" -gt 0 ] && sed "s/@T@/$2/" ${block "lock"}
      [ "$3" -gt 0 ] && sed "s/@T@/$3/" ${block "off"}
      true
    } > "$dir/hypridle.conf"
    exec ${lib.getExe hypridle} --config "$dir/hypridle.conf"
  '';

  # hyprsunset's ExecStart. It finds its config under $XDG_CONFIG_HOME.
  hyprsunset = pkgs.writeShellScript "orchard-hyprsunset" ''
    export PATH=${path}:$PATH
    set -- ${nightDefault}
    if [ -r ${state}/nightshift ]; then
      read -r a b c < ${state}/nightshift || true
      case "$a" in "" | *[!0-9]*) ;; *) set -- "$a" "$b" "$c" ;; esac
    fi
    dir=''${XDG_RUNTIME_DIR:-/tmp}/orchard/sunset
    mkdir -p "$dir/hypr"
    if [ "$2" = - ]; then
      : > "$dir/hypr/hyprsunset.conf"
      # Without a schedule: as the button last left it.
      if [ -e ${state}/nightshift-on ]; then set -- --temperature "$1"; else set -- --identity; fi
    else
      printf 'profile {\n    time = %s\n    identity = true\n}\nprofile {\n    time = %s\n    temperature = %s\n}\n' \
        "$3" "$2" "$1" > "$dir/hypr/hyprsunset.conf"
      set --
    fi
    XDG_CONFIG_HOME=$dir exec ${lib.getExe hyprsunset} "$@"
  '';

  services = pkgs.writeShellScriptBin "orchard-services" ''
    export PATH=${path}:$PATH
    dir=${state}
    # write NAME "VALUES" DEFAULT: prints "new" when the values changed.
    write() {
      old=$(cat "$dir/$1" 2>/dev/null || echo "$3")
      if [ ! -e "$dir/$1" ] && [ "$2" = "$3" ]; then
        return 1
      fi
      mkdir -p "$dir"
      printf '%s\n' "$2" > "$dir/$1.tmp" && mv "$dir/$1.tmp" "$dir/$1"
      [ "$old" != "$2" ]
    }
    num() { case "$1" in "" | *[!0-9]*) echo "orchard-services: not a number: $1" >&2; exit 2 ;; esac; }
    case "''${1:-}" in
      idle)
        [ $# -eq 4 ] || exit 2
        num "$2"; num "$3"; num "$4"
        if write idle "$2 $3 $4" "${idleDefault}"; then
          systemctl --user try-restart hypridle.service
        fi ;;
      nightshift)
        [ $# -eq 4 ] || exit 2
        num "$2"
        old=$(cat "$dir/nightshift" 2>/dev/null || echo "${nightDefault}")
        if write nightshift "$2 $3 $4" "${nightDefault}"; then
          if [ "''${old#* }" != "$3 $4" ]; then
            systemctl --user try-restart hyprsunset.service
          elif [ "$(${nightshift}/bin/orchard-nightshift status 2>/dev/null)" = on ]; then
            ${nightshift}/bin/orchard-nightshift on
          fi
        fi ;;
      *) echo "usage: orchard-services idle DIM LOCK OFF | nightshift TEMP FROM TO" >&2; exit 2 ;;
    esac
  '';
}
