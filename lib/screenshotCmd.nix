# orchard-screenshot: the engine behind Cmd+Shift+3/4/5, the Control Centre
# button and the shell's screenshot toolbar.
#
#   orchard-screenshot [full|area|window|record-full|record-area|record-stop]
#                      [--delay SECONDS] [--to pictures|desktop|documents|clipboard]
#                      [--pointer | --no-pointer]
#
# Options left out come from the preferences (screenshot.delay, .location
# and .pointer, over `qs ipc call preferences get`), then built-in defaults,
# so the keys work with the shell down. Files are named as macOS does.
# A selection (area or window) comes first, then the delay, then the
# capture. Recordings (Matroska, H.264) run until `record-stop` (or the same
# record mode again) stops wf-recorder through a pid file.
{
  pkgs,
  # Overridable so a check can put stubs in front.
  runtimeInputs ? with pkgs; [
    grim
    slurp
    wl-clipboard
    libnotify
    jq
    wf-recorder
    coreutils
  ],
}:
pkgs.writeShellApplication {
  name = "orchard-screenshot";
  inherit runtimeInputs;
  text = ''
    mode=''${1:-area}
    [ $# -eq 0 ] || shift
    delay="" to="" pointer=""
    while [ $# -gt 0 ]; do
      case $1 in
        --delay) delay=''${2:-}; shift 2 || exit 2 ;;
        --to) to=''${2:-}; shift 2 || exit 2 ;;
        --pointer) pointer=true; shift ;;
        --no-pointer) pointer=false; shift ;;
        *) echo "orchard-screenshot: unknown option $1" >&2; exit 2 ;;
      esac
    done

    # A preference's value (JSON: quotes dropped), else the default.
    pref() {
      local v
      v=$(qs ipc call preferences get "$1" 2>/dev/null | tr -d '"') || v=""
      case $v in "" | null | error*) v="" ;; esac
      echo "''${v:-$2}"
    }
    [ -n "$delay" ] || delay=$(pref screenshot.delay 0)
    [ -n "$to" ] || to=$(pref screenshot.location pictures)
    [ -n "$pointer" ] || pointer=$(pref screenshot.pointer false)
    case $delay in "" | *[!0-9]*) delay=0 ;; esac
    [ "$delay" -le 30 ] || delay=30
    case $to in pictures | desktop | documents | clipboard) ;; *) to=pictures ;; esac
    [ "$pointer" = true ] || pointer=false

    # A missing notification daemon must not fail a capture that worked.
    notify() { notify-send "$@" || true; }

    pidfile="''${XDG_RUNTIME_DIR:-/tmp}/orchard-recording.pid"
    recording() { [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; }

    if [ "$mode" = record-stop ] || { recording && case $mode in record-*) true ;; *) false ;; esac; }; then
      if recording; then
        pid=$(cat "$pidfile")
        kill -INT "$pid"
        # wf-recorder only notices a stop (INT or TERM) when the next frame
        # arrives, which a still screen may not send for a while: after a
        # few seconds end it anyway. The file is Matroska, which plays when
        # cut short.
        for _ in 1 2 3 4 5 6 7 8; do
          kill -0 "$pid" 2>/dev/null || exit 0
          sleep 0.5
        done
        kill -TERM "$pid" 2>/dev/null || true
        sleep 1
        kill -KILL "$pid" 2>/dev/null || true
      fi
      exit 0
    fi

    # Where files go ("clipboard" keeps screenshots off disk).
    case $to in
      desktop) dir=''${XDG_DESKTOP_DIR:-$HOME/Desktop} ;;
      documents) dir=''${XDG_DOCUMENTS_DIR:-$HOME/Documents} ;;
      *) dir=''${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots ;;
    esac
    stamp=$(date '+%Y-%m-%d at %-I.%M.%S %p')

    # The boxes of the windows on screen, for slurp to pick one.
    pick_window() {
      local ws boxes
      ws=$(hyprctl monitors -j | jq -c '[.[].activeWorkspace.id]')
      boxes=$(hyprctl clients -j | jq -r --argjson ws "$ws" \
        '.[] | select(.mapped and (.hidden | not) and (.workspace.id as $w | $ws | index($w))) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
      [ -n "$boxes" ] || return 1
      printf '%s\n' "$boxes" | slurp -r
    }

    region=""
    case $mode in
      full | record-full) ;;
      area | record-area) region=$(slurp) || exit 0 ;;
      window) region=$(pick_window) || exit 0 ;;
      *) echo "orchard-screenshot: unknown mode $mode" >&2; exit 2 ;;
    esac
    [ "$delay" -eq 0 ] || sleep "$delay"

    case $mode in
      record-*)
        vdir=''${XDG_VIDEOS_DIR:-$HOME/Videos}
        [ "$to" = clipboard ] || vdir=$dir
        mkdir -p "$vdir"
        f="$vdir/Screen Recording $stamp.mkv"
        args=()
        [ -z "$region" ] || args+=(-g "$region")
        wf-recorder "''${args[@]}" -f "$f" &
        rec=$!
        echo "$rec" >"$pidfile"
        rc=0
        wait "$rec" || rc=$?
        rm -f "$pidfile"
        # SIGINT is how a recording ends normally.
        if [ -s "$f" ]; then
          notify "Screen Recording" "$(basename "$f")"
        else
          notify -u critical "Screen Recording" "The recording failed (wf-recorder exit $rc)."
          exit 1
        fi
        ;;
      *)
        args=()
        [ "$pointer" = false ] || args+=(-c)
        [ -z "$region" ] || args+=(-g "$region")
        if [ "$to" = clipboard ]; then
          grim "''${args[@]}" - | wl-copy
          notify "Screenshot" "Copied to the clipboard"
        else
          mkdir -p "$dir"
          f="$dir/Screenshot $stamp.png"
          grim "''${args[@]}" "$f"
          wl-copy <"$f"
          notify -i "$f" "Screenshot" "$(basename "$f")"
        fi
        ;;
    esac
  '';
}
