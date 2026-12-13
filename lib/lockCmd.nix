# hypridle's lock_cmd: runs the lock screen (lock.qml) and starts it again
# if it crashes. Hyprland keeps the session locked behind its "lock screen
# crashed" screen and (misc.allow_session_lock_restore) lets the new
# instance take the lock back; without this the user had to switch to a TTY.
#
# Only crash signals restart it. A normal exit (unlocked, or lock.qml's 15 s
# give-up) and the SIGTERM a newer instance sends when it takes over (see
# killOthers in lock.qml) end the loop; restarting those would fight the
# newer lock. A lock.qml that fails to load leaves Quickshell running with
# no window, which no wrapper can see; that is why every lock request still
# starts a new instance (no single unit, no --no-duplicate).
{
  pkgs,
  quickshell,
  lockQml,
  # Crash restarts before giving up (a lock that crashes at once every time).
  maxRestarts ? 5,
}:
pkgs.writeShellScript "orchard-lock" ''
  restarts=0
  while :; do
    rc=0
    ${quickshell} -p ${lockQml} || rc=$?
    case $rc in
      # 128 + SIGILL, SIGABRT, SIGBUS, SIGFPE, SIGSEGV
      132 | 134 | 135 | 136 | 139) ;;
      *) exit "$rc" ;;
    esac
    restarts=$((restarts + 1))
    if [ "$restarts" -gt ${toString maxRestarts} ]; then
      echo "orchard-lock: lock screen crashed $restarts times, giving up" >&2
      exit "$rc"
    fi
    echo "orchard-lock: lock screen crashed (exit $rc), restarting" >&2
  done
''
