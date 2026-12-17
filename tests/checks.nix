{ pkgs }:
let
  inherit (pkgs) lib;
  shellLib = import ../lib { inherit lib; };
  inherit (shellLib.render) defaultMonitors renderHyprland renderGreeter;

  macbookMonitors = [
    {
      output = "eDP-1";
      mode = "preferred";
      position = "0x0";
      scale = 2;
    }
  ]
  ++ defaultMonitors;

  adwaita = shellLib.icons.resolveIcons {
    inherit pkgs;
    package = pkgs.adwaita-icon-theme;
    name = "Adwaita";
    logo = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg";
  };

  # A generated tree as the module would build it for a notched laptop.
  shellConfig = shellLib.mkShellConfig {
    inherit pkgs;
    machine = {
      loginUser = "alice";
      displayName = "Alice";
      notch = {
        output = "eDP-1";
        left = 761;
        right = 967;
      };
      wallpaper = "/nix/store/example-wallpaper.jpg";
    };
    icons = adwaita;
  };

  hyprDefault = pkgs.writeText "hyprland-default.lua" (renderHyprland {
    monitors = defaultMonitors;
    keybindings = "super";
    terminal = "ghostty";
    extraConfig = "";
  });
  hyprMacbook = pkgs.writeText "hyprland-macbook.lua" (renderHyprland {
    monitors = macbookMonitors;
    keybindings = "toshy";
    terminal = "foot --app-id \"x\"";
    extraConfig = "-- extra";
    xkb = macbookXkb;
    cursor = {
      name = "macOS";
      size = 24;
    };
  });
  hyprWindows = pkgs.writeText "hyprland-windows.lua" (renderHyprland {
    monitors = defaultMonitors;
    keybindings = "windows";
    terminal = "ghostty";
    extraConfig = "";
  });
  hyprBars = pkgs.writeText "hyprland-bars.lua" (renderHyprland {
    monitors = defaultMonitors;
    keybindings = "windows";
    terminal = "ghostty";
    extraConfig = "";
    titleBars = {
      plugin = "${pkgs.hyprlandPlugins.hyprbars}/lib/libhyprbars.so";
      alignment = "right";
    };
  });
  macbookXkb = {
    layout = "de";
    variant = "nodeadkeys";
    options = "caps:escape";
  };
  greeterArgs = {
    qml = shellConfig;
    inherit (pkgs) quickshell hyprland;
  };
  greeterDefault = pkgs.writeText "greeter-default.lua" (
    renderGreeter (greeterArgs // { monitors = defaultMonitors; })
  );
  greeterMacbook = pkgs.writeText "greeter-macbook.lua" (
    renderGreeter (
      greeterArgs
      // {
        monitors = macbookMonitors;
        xkb = macbookXkb;
      }
    )
  );
in
{
  # toLua is what every generated Lua value goes through.
  render-unit =
    let
      inherit (shellLib.lua) toLua;
      cases = [
        {
          got = toLua "o'brien \"x\" \\";
          want = ''"o'brien \"x\" \\"'';
        }
        {
          got = toLua {
            output = "eDP-1";
            scale = 2;
          };
          want = ''{ output = "eDP-1", scale = 2 }'';
        }
        {
          got = toLua null;
          want = "nil";
        }
        {
          got = toLua "a\nb";
          want = ''"a\nb"'';
        }
        {
          got = toLua [
            1
            1.5
            true
            [ ]
          ];
          want = "{ 1, 1.5, true, {} }";
        }
        {
          got = toLua {
            "a-b" = false;
            "end" = 1;
            x_1 = { };
          };
          want = ''{ ["a-b"] = false, ["end"] = 1, x_1 = {} }'';
        }
      ];
    in
    pkgs.runCommand "render-unit" { } ''
      ${lib.concatImapStringsSep "\n" (i: c: ''
        diff -u ${pkgs.writeText "want-${toString i}" c.want} ${pkgs.writeText "got-${toString i}" c.got} \
          || { echo "toLua case ${toString i} differs"; exit 1; }
      '') cases}
      touch $out
    '';

  # Compositor config for the macOS-like Hyprland session. verify-config
  # catches unknown keys/leaves (parse + semantic); the greps pin the
  # contract the shell depends on (layer namespaces, special
  # workspaces); the QML tests and qmllint cover the shell sources.
  shell =
    pkgs.runCommand "orchard"
      {
        nativeBuildInputs = [
          pkgs.hyprland
          pkgs.qt6.qtdeclarative
        ];
        QT_QPA_PLATFORM = "offscreen";
        # The bare nixpkgs qtdeclarative has no wrapper to set this.
        QML_IMPORT_PATH = "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml";
      }
      ''
        export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
        verify() {
          out_txt=$(Hyprland --verify-config -c "$1" 2>&1) || true
          echo "$out_txt"
          echo "$out_txt" | grep -qx 'config ok' || { echo "$1: verify-config did not report config ok"; exit 1; }
        }
        has() { grep -qF -- "$2" "$1" || { echo "$1: missing literal: $2"; exit 1; }; }
        hasnt() { ! grep -qF -- "$2" "$1" || { echo "$1: unexpected literal: $2"; exit 1; }; }

        # Session renders: the default (no monitor overrides, physical Super
        # is Cmd) and a MacBook-like one (notch panel, Toshy chords).
        for lua in ${hyprDefault} ${hyprMacbook} ${hyprWindows} ${hyprBars}; do
          verify "$lua"
          for lit in 'float = true' 'special:minimized' \
            'special:hidden' 'orchard-bar' 'orchard-controlcentre' 'orchard-menu' \
            'orchard-dock' 'orchard-spotlight' 'orchard-switcher' 'orchard-banners' 'orchard-notifcentre' 'orchard-osd' 'orchard-forcequit' 'orchard-missioncontrol' 'ipc call spotlight' 'ipc call osd flash ' 'ipc call missioncontrol toggle' 'XF86LaunchA' \
            'allow_session_lock_restore' 'loginctl lock-session' 'snap_to(' 'cycle_app_windows(-1)' 'ipc call switcher release' 'direction = "up"' 'ipc call missioncontrol close' 'ipc call snap preview' 'ipc call snap clear' 'local function shown_workspaces()'; do
            has "$lua" "$lit"
          done
          # Apps' own maximize (title-bar button, double-click) must work.
          hasnt "$lua" 'suppress_event = "maximize"'
          # The shell sends only lib/hypr.js's actions; each must exist here.
          acts=$(sed -n '/^var ACTIONS = {/,/^};/s/^ *\([a-z_]*\):.*/\1/p' ${../shell/qml/lib/hypr.js})
          [ -n "$acts" ] || { echo "no actions parsed from lib/hypr.js"; exit 1; }
          for act in $acts; do
            has "$lua" "function orchard.$act("
          done
          # Apps' own minimize button parks the window like Cmd+M.
          has "$lua" 'hl.on("window.minimize"'
          has "$lua" 'function orchard.space('
          has "$lua" 'function orchard.move_to_space('
        done
        # Spaces keys: Cmd+Option in `super` mode, the slice's Ctrl chords
        # under Toshy.
        has ${hyprDefault} 'space_binds("SUPER + ALT", "SUPER + ALT + SHIFT")'
        has ${hyprMacbook} 'space_binds("SUPER + ALT + SHIFT", "SUPER + CTRL + SHIFT")'
        hasnt ${hyprDefault} '"eDP-1"'
        hasnt ${hyprDefault} 'SUPER + ALT + CTRL'
        has ${hyprDefault} 'local cmd  = "SUPER"'
        has ${hyprDefault} '"SUPER + SHIFT + 3"'
        has ${hyprMacbook} '"SUPER + SHIFT + 3"'
        # `windows` mode: Alt+Tab drives the switcher and its release watcher
        # follows Alt, Win+Tab is Mission Control, the Mac chords are parked.
        has ${hyprWindows} 'hl.bind("ALT + TAB", switcher_step("next"))'
        has ${hyprWindows} 'local release_keys = { "Alt_L", "Alt_R" }'
        has ${hyprWindows} 'hl.bind("ALT + F4"'
        has ${hyprWindows} 'hl.bind("SUPER + TAB", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))'
        has ${hyprWindows} 'space_binds("SUPER + CTRL", "SUPER + CTRL + SHIFT")'
        has ${hyprWindows} 'local cmd  = "SUPER + ALT + CTRL"'
        hasnt ${hyprWindows} 'hl.bind("SUPER + W"'
        # Title bars are off unless asked for, and load the plugin when on.
        hasnt ${hyprWindows} 'hyprbars'
        has ${hyprBars} 'hl.plugin.load(settings.titleBars.plugin)'
        has ${hyprBars} 'alignment = "right"'
        has ${hyprDefault} 'local release_keys = { "Control_L", "Control_R", "Super_L", "Super_R" }'
        has ${hyprDefault} '"SUPER + SHIFT + TAB"'
        has ${hyprDefault} '"SUPER + RETURN"'
        # Cmd+W is the compositor's in super mode only (under Toshy the app
        # gets Ctrl+W); Cmd+Q is bound in both, and Toshy's Alt+F4 closes.
        has ${hyprDefault} 'hl.bind("SUPER + W"'
        hasnt ${hyprMacbook} 'hl.bind("SUPER + W"'
        has ${hyprMacbook} 'hl.bind("ALT + F4"'
        hasnt ${hyprDefault} 'hl.bind("ALT + F4"'
        has ${hyprDefault} 'hl.bind(cmd .. " + Q"'
        has ${hyprMacbook} 'hl.bind(cmd .. " + Q"'
        # ...and the Toshy slice sends Cmd+Q as that chord.
        grep -qF 'C("RC-q"):              C("Super-Alt-C-q")' ${../shell/toshy/hyprland-slice.py} || { echo "slice lacks the Cmd+Q chord"; exit 1; }
        # The brightness keys and the shell's display sliders share one curve.
        has ${hyprDefault} 'brightnessctl -e4 '
        grep -qF 'displayExponent: 4' ${../shell/qml/Tokens.qml} || { echo "Tokens.displayExponent differs from the keys' -e4"; exit 1; }
        # Any vendor's keyboard backlight, the same glob as the shell's.
        has ${hyprDefault} "brightnessctl -d '*kbd_backlight*' set"
        grep -qF 'keyboardBacklight: "*kbd_backlight*"' ${../shell/qml/Tokens.qml} || { echo "Tokens.keyboardBacklight differs from the keys' glob"; exit 1; }
        ! grep -rqF '"kbd_backlight"' ${../shell/qml} --exclude-dir=tests || { echo "a hard-coded kbd_backlight device is left in the shell"; exit 1; }
        # Super+Up is Cmd+Up in `super` mode; only Toshy's Ctrl+Up uses it.
        hasnt ${hyprDefault} '"SUPER + UP"'
        has ${hyprMacbook} '"SUPER + UP"'
        has ${hyprMacbook} '"eDP-1"'
        has ${hyprMacbook} 'scale = 2'
        has ${hyprMacbook} 'SUPER + ALT + CTRL'
        has ${hyprMacbook} 'terminal = "foot --app-id \"x\""'
        has ${hyprMacbook} '-- extra'
        # The keyboard layout reaches both configs (US when not given).
        for lua in ${hyprDefault} ${greeterDefault}; do
          has "$lua" 'layout = "us"'
        done
        for lua in ${hyprMacbook} ${greeterMacbook}; do
          has "$lua" 'xkb = { layout = "de", options = "caps:escape", variant = "nodeadkeys" }'
          has "$lua" 'kb_layout'
          hasnt "$lua" 'kb_layout = "us"'
        done
        # The cursor is set only when given (appearance.enable).
        has ${hyprMacbook} 'cursor = { name = "macOS", size = 24 }'
        hasnt ${hyprDefault} 'cursor = {'

        # The login compositor config, with real store paths filled in.
        for lua in ${greeterDefault} ${greeterMacbook}; do
          ! grep -q '@[a-z]*@' "$lua" || { echo "$lua has unfilled placeholders"; exit 1; }
          verify "$lua"
          for lit in 'hyprland.start' 'hl.dsp.exit()' 'greeter.qml' 'XCURSOR_THEME'; do
            has "$lua" "$lit"
          done
          ! grep -q 'hl.bind' "$lua" || { echo "$lua: greeter must have no binds"; exit 1; }
        done
        hasnt ${greeterDefault} '"eDP-1"'
        has ${greeterMacbook} '"eDP-1"'
        has ${greeterMacbook} 'scale = 2'

        qml=${../shell/qml}

        # A dir with a qmldir only exposes the types it lists: an
        # unlisted file is "not a type" at runtime, and qmllint
        # doesn't notice. Every component beside a qmldir must be in it.
        for d in $(find "$qml" -name qmldir -exec dirname {} \;); do
          for f in "$d"/*.qml; do
            b=$(basename "$f")
            # Entry files, not components.
            [ "$b" = shell.qml ] || [ "$b" = lock.qml ] || [ "$b" = greeter.qml ] && continue
            grep -qE "[[:space:]]$b\$" "$d/qmldir" || { echo "not in $d/qmldir: $b"; exit 1; }
          done
        done
        # Run the tests and lint on the source tree and on a generated one
        # (rendered Machine.qml, resolved icons, no tests/).
        for tree in $qml ${shellConfig}; do
          qmltestrunner -input $qml/tests -import $tree

          # qmllint: the categories below are fatal; the rest
          # (uncreatable-type on PanelWindow, incompatible-type on
          # UntypedObjectModel targets) are Quickshell typeinfo gaps.
          # A crash or an empty run must not pass: qmllint exits
          # non-zero on any warning, so a non-zero exit with no
          # diagnostic output at all is a tool failure.
          files=$(find $tree/ -name '*.qml' -not -path '*/tests/*')
          [ -n "$files" ] || { echo "qmllint: no qml files found in $tree"; exit 1; }
          rc=0
          lint=$(qmllint -I ${pkgs.qt6.qtdeclarative}/lib/qt-6/qml -I ${pkgs.quickshell}/lib/qt-6/qml -I $tree \
            $files 2>&1) || rc=$?
          echo "$lint"
          if [ "$rc" -ne 0 ] && ! echo "$lint" | grep -qE '^(Warning|Error|Info):'; then
            echo "qmllint failed (exit $rc) without diagnostics"; exit 1
          fi
          if echo "$lint" | grep -E '\[(syntax|import|unqualified|missing-property|unused-imports|id-shadows-member|block-scope-var-declaration)\]'; then
            echo "qmllint: fatal warnings above"; exit 1
          fi
        done
        [ ! -e ${shellConfig}/tests ] || { echo "generated tree still has tests/"; exit 1; }
        grep -qF 'loginUser: "alice"' ${shellConfig}/Machine.qml || { echo "generated Machine.qml lacks loginUser"; exit 1; }
        grep -qF 'wallpaper: "/nix/store/example-wallpaper.jpg"' ${shellConfig}/Machine.qml || { echo "generated Machine.qml lacks wallpaper"; exit 1; }
        [ -s ${shellConfig}/icons/wifi-2.svg ] || { echo "generated tree lacks resolved icons"; exit 1; }
        # Every icon drawn for the shell reaches the generated tree.
        for f in ${../shell/qml/icons}/*.svg; do
          [ -s ${shellConfig}/icons/$(basename "$f") ] || { echo "generated tree lacks icons/$(basename "$f")"; exit 1; }
        done
        touch $out
      '';

  # The shell actually loads. qmllint and the unit tests don't instantiate
  # most components, so a load error (two Component.onCompleted in one
  # file, a bad binding) passes them and then takes down the whole shell
  # after a rebuild. This starts shell.qml of the generated tree on a
  # headless sway (it has the layer-shell Quickshell's windows need) and
  # wants "Configuration Loaded". lock.qml and greeter.qml are not run
  # (a session lock must never be tried on a live session).
  shell-load =
    pkgs.runCommand "orchard-shell-load"
      {
        nativeBuildInputs = [
          # Not the wrapper: that starts itself under dbus-run-session,
          # which needs a system dbus config the sandbox lacks.
          pkgs.sway-unwrapped
          pkgs.quickshell
        ];
      }
      ''
        export XDG_RUNTIME_DIR=$TMPDIR/xdg HOME=$TMPDIR/home
        mkdir -m 700 -p "$XDG_RUNTIME_DIR" "$HOME"
        export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman
        : > "$TMPDIR/sway.conf"
        sway -c "$TMPDIR/sway.conf" > "$TMPDIR/sway.log" 2>&1 &
        sway=$!
        for _ in $(seq 50); do
          [ -S "$XDG_RUNTIME_DIR/wayland-1" ] && break
          sleep 0.2
        done
        [ -S "$XDG_RUNTIME_DIR/wayland-1" ] || { cat "$TMPDIR/sway.log"; echo "headless sway did not start"; exit 1; }
        export WAYLAND_DISPLAY=wayland-1
        # No GPU in the sandbox.
        export QT_QUICK_BACKEND=software

        rc=0
        timeout 15 quickshell -p ${shellConfig}/shell.qml > "$TMPDIR/qs.log" 2>&1 || rc=$?
        kill $sway 2>/dev/null || true
        cat "$TMPDIR/qs.log"
        # timeout's 124 is the shell still running when we stopped it.
        [ "$rc" -eq 124 ] || { echo "quickshell exited early (exit $rc)"; exit 1; }
        grep -q 'Configuration Loaded' "$TMPDIR/qs.log" || { echo "shell.qml did not finish loading"; exit 1; }
        ! grep -qE 'Failed to load configuration|caused by' "$TMPDIR/qs.log" || { echo "shell.qml failed to load"; exit 1; }
        touch $out
      '';

  # orchard-screenshot (lib/screenshotCmd.nix), with stubs in place of grim,
  # slurp, Hyprland, the preferences and the recorder: each mode and option
  # reaches the right command.
  screenshot-cmd =
    let
      stub = name: body: pkgs.writeShellScriptBin name body;
      log = ''echo "${"$"}{0##*/} $*" >> "$TMPDIR/log"'';
      stubs = [
        (stub "grim" ''
          ${log}
          last=''${!#}
          if [ "$last" = - ]; then echo PNG; else echo PNG > "$last"; fi
        '')
        # The selection: a fixed region; stdin (window boxes) is recorded.
        (stub "slurp" ''
          ${log}
          [ -t 0 ] || cat > "$TMPDIR/slurp-stdin"
          echo "10,20 300x200"
        '')
        (stub "wl-copy" ''
          ${log}
          cat > /dev/null
        '')
        (stub "notify-send" "${log}")
        (stub "hyprctl" ''
          case $1 in
            monitors) echo '[{"activeWorkspace":{"id":1}},{"activeWorkspace":{"id":3}}]' ;;
            clients) echo '[
              {"mapped":true,"hidden":false,"workspace":{"id":1},"at":[5,6],"size":[700,500]},
              {"mapped":true,"hidden":false,"workspace":{"id":2},"at":[9,9],"size":[10,10]},
              {"mapped":true,"hidden":true,"workspace":{"id":1},"at":[1,1],"size":[20,20]},
              {"mapped":false,"hidden":false,"workspace":{"id":3},"at":[2,2],"size":[30,30]},
              {"mapped":true,"hidden":false,"workspace":{"id":3},"at":[800,40],"size":[400,300]}]' ;;
          esac
        '')
        # Preferences: only screenshot.location answers (as JSON).
        (stub "qs" ''
          [ "$5" = screenshot.location ] && [ -n "''${PREF_LOCATION:-}" ] && echo "\"$PREF_LOCATION\""
          exit 0
        '')
        (stub "wf-recorder" ''
          ${log}
          while [ $# -gt 0 ]; do [ "$1" = -f ] && out=$2; shift; done
          echo VIDEO > "$out"
        '')
      ];
      cmd = import ../lib/screenshotCmd.nix {
        inherit pkgs;
        runtimeInputs = stubs ++ [
          pkgs.jq
          pkgs.coreutils
        ];
      };
    in
    pkgs.runCommand "screenshot-cmd" { } ''
      export HOME=$TMPDIR/home XDG_RUNTIME_DIR=$TMPDIR/run
      mkdir -p $HOME $XDG_RUNTIME_DIR
      unset XDG_PICTURES_DIR XDG_DESKTOP_DIR XDG_DOCUMENTS_DIR XDG_VIDEOS_DIR
      sc=${lib.getExe cmd}
      run() { : > $TMPDIR/log; rm -f $TMPDIR/slurp-stdin; $sc "$@"; }
      has() { grep -qE "$1" $TMPDIR/log || { echo "log lacks: $1"; cat $TMPDIR/log; exit 1; }; }
      hasnt() { ! grep -qE "$1" $TMPDIR/log || { echo "log has: $1"; cat $TMPDIR/log; exit 1; }; }

      # Whole screen, saved to Pictures/Screenshots (macOS naming) and copied.
      run full --to pictures --no-pointer
      has "grim $HOME/Pictures/Screenshots/Screenshot [0-9]{4}-[0-9]{2}-[0-9]{2} at "
      hasnt "grim -c"
      has "wl-copy"
      has "notify-send -i"
      ls $HOME/Pictures/Screenshots/*.png > /dev/null

      # A region with the pointer, to the clipboard only.
      run area --to clipboard --pointer
      has "grim -c -g 10,20 300x200 -$"
      has "wl-copy"
      hasnt "notify-send -i"

      # Window mode offers only mapped, visible windows on the shown workspaces.
      run window --to desktop
      [ "$(wc -l < $TMPDIR/slurp-stdin)" = 2 ] || { echo "window boxes:"; cat $TMPDIR/slurp-stdin; exit 1; }
      grep -qx "5,6 700x500" $TMPDIR/slurp-stdin
      grep -qx "800,40 400x300" $TMPDIR/slurp-stdin
      has "slurp -r"
      has "grim -g 10,20 300x200 $HOME/Desktop/Screenshot "

      # The preference answers when no option is given; a bad one falls back.
      PREF_LOCATION=documents run full
      has "grim $HOME/Documents/Screenshot "
      PREF_LOCATION=elsewhere run full
      has "grim $HOME/Pictures/Screenshots/Screenshot "
      run full --delay abc --to nope
      has "grim $HOME/Pictures/Screenshots/Screenshot "

      # A delay waits, after the selection.
      start=$(date +%s)
      run area --delay 2 --to clipboard
      [ $(( $(date +%s) - start )) -ge 2 ] || { echo "delay did not wait"; exit 1; }

      # Recording: the recorder gets the region and a file; no pid file left.
      run record-area --to desktop
      has "wf-recorder -g 10,20 300x200 -f $HOME/Desktop/Screen Recording "
      [ ! -e $XDG_RUNTIME_DIR/orchard-recording.pid ] || { echo "pid file left"; exit 1; }
      run record-full --to clipboard
      has "wf-recorder -f $HOME/Videos/Screen Recording "
      # Nothing recording: stop is a no-op.
      run record-stop
      hasnt "wf-recorder"

      # Unknown mode or option: usage error.
      ! $sc bogus 2> /dev/null || { echo "bogus mode accepted"; exit 1; }
      ! $sc full --bogus 2> /dev/null || { echo "bogus option accepted"; exit 1; }
      touch $out
    '';

  # The lock wrapper restarts a crashed lock screen, and only a crashed one:
  # an unlock (exit 0) or a newer instance's SIGTERM ends it, and a lock
  # that crashes every time is given up on.
  lock-restart =
    let
      # Stands in for quickshell: each run is logged, and $behaviour lists
      # how successive runs end.
      fake = pkgs.writeShellScript "fake-quickshell" ''
        echo "$*" >> "$TMPDIR/runs"
        n=$(wc -l < "$TMPDIR/runs")
        set -- $behaviour
        shift $((n - 1)) 2>/dev/null || true
        case ''${1:-segv} in
          segv) kill -SEGV $$ ;;
          abrt) kill -ABRT $$ ;;
          term) kill -TERM $$ ;;
          ok) exit 0 ;;
        esac
      '';
      lock = shellLib.lockCmd {
        inherit pkgs;
        quickshell = fake;
        lockQml = "/lock.qml";
        maxRestarts = 2;
      };
    in
    pkgs.runCommand "lock-restart" { } ''
      runs() { wc -l < "$TMPDIR/runs"; }
      try() { rm -f "$TMPDIR/runs"; export behaviour="$1"; rc=0; ${lock} 2>/dev/null || rc=$?; }

      try "segv abrt ok"
      [ "$(runs)" = 3 ] && [ "$rc" = 0 ] || { echo "crashes: $(runs) runs, rc $rc (want 3, 0)"; exit 1; }
      # Exactly these: --no-duplicate would make a lock request while a
      # windowless (failed) lock.qml runs a silent no-op (lib/lockCmd.nix).
      grep -qx -- '-p /lock.qml' "$TMPDIR/runs" || { echo "wrong arguments: $(cat "$TMPDIR/runs")"; exit 1; }

      try "ok"
      [ "$(runs)" = 1 ] || { echo "unlock: restarted ($(runs) runs)"; exit 1; }

      try "term"
      [ "$(runs)" = 1 ] || { echo "SIGTERM (taken over): restarted ($(runs) runs)"; exit 1; }

      try "segv segv segv segv"
      [ "$(runs)" = 3 ] && [ "$rc" = 139 ] || { echo "crash loop: $(runs) runs, rc $rc (want 3, 139)"; exit 1; }
      touch $out
    '';

  # The Hyprland patch the NixOS module applies still applies to nixpkgs'
  # Hyprland source (a dry run: Hyprland itself is not built).
  hyprland-patch-applies =
    pkgs.runCommand "hyprland-patch-applies" { nativeBuildInputs = [ pkgs.patch ]; }
      ''
        patch --dry-run -p1 -d ${pkgs.hyprland.src} < ${../patches/hyprland-client-minimize.patch}
        touch $out
      '';

  # The Toshy splice inserts the block once, replaces a block written under
  # the pre-rename markers (an existing config must not end up with two),
  # and is idempotent.
  toshy-splice = pkgs.runCommand "toshy-splice" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    splice=${../shell/toshy/splice.py}
    printf '%s\n' '# chords v1' > snippet.py
    BEGIN='# >>> nix-managed: orchard hyprland chords >>>'
    LBEGIN='# >>> nix-managed: macos-shell hyprland chords >>>'
    count() { grep -cF -- "$2" "$1" || true; }

    # Fresh config: inserted once, before the slice end marker.
    printf '%s\n' 'before' '###  SLICE_MARK_END: user_apps' 'after' > fresh.py
    python3 $splice fresh.py snippet.py
    [ "$(count fresh.py "$BEGIN")" = 1 ] || { echo "fresh: block not inserted once"; exit 1; }
    [ "$(count fresh.py '# chords v1')" = 1 ] || { echo "fresh: snippet missing"; exit 1; }

    # Legacy block: replaced, legacy markers gone, content updated.
    printf '%s\n' 'before' "$LBEGIN" '# chords v0' \
      '# <<< nix-managed: macos-shell hyprland chords <<<' \
      '###  SLICE_MARK_END: user_apps' 'after' > legacy.py
    python3 $splice legacy.py snippet.py
    [ "$(count legacy.py macos-shell)" = 0 ] || { echo "legacy: markers remain"; exit 1; }
    [ "$(count legacy.py "$BEGIN")" = 1 ] || { echo "legacy: new block missing or duplicated"; exit 1; }
    [ "$(count legacy.py '# chords v0')" = 0 ] || { echo "legacy: old content remains"; exit 1; }
    [ "$(count legacy.py '# chords v1')" = 1 ] || { echo "legacy: snippet missing"; exit 1; }

    # The slice itself runs, and sends the Spaces keys to the chords
    # binds-toshy.lua binds (keyszer's names stubbed out).
    cat > stub.py <<'PY'
    import sys
    maps = {}
    ns = dict(DESKTOP_ENV="hyprland", C=lambda s: s, cnfg=None, ctx_app_is_remote=False,
              keymap=lambda name, d, when=None: maps.update(d))
    exec(open(sys.argv[1]).read(), ns)
    want = {"Super-Left": "Super-Alt-Shift-Left", "LC-Right": "Super-Alt-Shift-Right",
            "Super-9": "Super-Alt-Shift-9", "LC-Alt-1": "Super-C-Shift-1",
            "Super-Alt-Left": "Super-C-Shift-Left", "RC-Tab": "Super-Alt-C-Tab"}
    bad = {k: maps.get(k) for k, v in want.items() if maps.get(k) != v}
    assert not bad, bad
    PY
    python3 stub.py ${../shell/toshy/hyprland-slice.py}

    # Rerun: byte-identical.
    for f in fresh legacy; do
      cp $f.py $f.before
      python3 $splice $f.py snippet.py
      cmp $f.py $f.before || { echo "$f: rerun changed the file"; exit 1; }
    done
    touch $out
  '';

  # The pairing agent builds (flake8) and its pure helpers pass.
  bt-agent =
    let
      agent = shellLib.btAgent { inherit pkgs; };
    in
    pkgs.runCommand "bt-agent-self-test" { } ''
      ${agent}/bin/orchard-bt-agent --self-test
      touch $out
    '';

  # The pinentry builds (flake8), its Assuan handling passes, and it hands
  # over to the fallback when no shell is listening.
  pinentry =
    let
      pe = shellLib.pinentry {
        inherit pkgs;
        fallback = pkgs.writeShellScriptBin "fake-fallback" "echo fallback-ran";
      };
    in
    pkgs.runCommand "pinentry-self-test" { } ''
      ${pe}/bin/orchard-pinentry --self-test
      [ "$(readlink ${pe}/bin/pinentry)" = orchard-pinentry ]
      out_txt=$(XDG_RUNTIME_DIR=$TMPDIR ${pe}/bin/pinentry </dev/null)
      [ "$out_txt" = fallback-ran ] || { echo "no fallback: $out_txt"; exit 1; }
      touch $out
    '';

  # Status icons are resolved from an icon theme at build time. Parity
  # hashes pin that Adwaita 51 gives the same files the shell used to vendor.
  icons-adwaita =
    let
      icons = import ../lib/icons.nix { inherit (pkgs) lib; };
      resolved = icons.resolveIcons {
        inherit pkgs;
        package = pkgs.adwaita-icon-theme;
        name = "Adwaita";
        logo = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg";
      };
    in
    pkgs.runCommand "icons-adwaita" { } ''
      for s in ${lib.concatStringsSep " " (lib.attrNames icons.slots)} apple-logo control-centre lock screenshot gear dock; do
        [ -s ${resolved}/$s.svg ] || { echo "missing icon: $s"; exit 1; }
      done
      check() { echo "$2  ${resolved}/$1.svg" | sha256sum -c -; }
      check wifi-2 9ca1ac08fc37a610ede54a34a51c9300cc4fbf45220ce1a0acd2745d5a70d794
      check bluetooth-on aaa724d6ba9a0eec2eaa90a0e9643d392f976348ca76afc4a60eb1dfb85ea7b5
      check apple-logo 27fb7de01cf47d408bf769b5258f60ce7bb40cb7f2eae2103ba00918adc21006
      touch $out
    '';

  icons-missing-fails =
    let
      icons = import ../lib/icons.nix { inherit (pkgs) lib; };
      fake =
        pkgs.runCommand "fake-icon-theme" { }
          "mkdir -p $out/share/icons/Fake && touch $out/share/icons/Fake/index.theme";
      broken = icons.resolveIcons {
        inherit pkgs;
        package = fake;
        name = "Fake";
        logo = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg";
      };
      failed = pkgs.testers.testBuildFailure broken;
    in
    pkgs.runCommand "icons-missing-fails" { } ''
      grep -F 'has no battery-level-100-plugged-in-symbolic.svg' ${failed}/testBuildFailure.log
      touch $out
    '';

  # A theme name that is not in the package names the ones that are.
  icons-wrong-name-fails =
    let
      icons = import ../lib/icons.nix { inherit (pkgs) lib; };
      failed = pkgs.testers.testBuildFailure (
        icons.resolveIcons {
          inherit pkgs;
          package = pkgs.adwaita-icon-theme;
          name = "adwaita";
          logo = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg";
        }
      );
    in
    pkgs.runCommand "icons-wrong-name-fails" { } ''
      grep -F "icon theme 'adwaita' is not in" ${failed}/testBuildFailure.log
      grep -E 'set statusIcons.name to one of: .*Adwaita' ${failed}/testBuildFailure.log
      touch $out
    '';
}
