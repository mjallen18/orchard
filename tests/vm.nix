{ pkgs, self }:
# Boots the whole thing in a VM: greetd's greeter, a typed login, the UWSM
# session with the shell, the window actions over Hyprland's socket, and the
# lock screen. Hyprland renders through Mesa's kms_swrast on a virtio GPU,
# so this runs without a host GPU (and without KVM, slowly).
pkgs.testers.runNixOSTest {
  name = "orchard-session";

  # apple-cursor (the greeter's cursor) is unfree, so the node evaluates its
  # own nixpkgs instead of the test's read-only one.
  node.pkgs = null;
  node.pkgsReadOnly = false;

  nodes.machine =
    { lib, ... }:
    {
      imports = [
        self.nixosModules.default
        self.inputs.home-manager.nixosModules.home-manager
      ];
      nixpkgs.hostPlatform = pkgs.stdenv.hostPlatform.system;
      nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "apple_cursor";

      virtualisation = {
        qemu.options = [
          "-vga none"
          "-device virtio-gpu-pci"
          # For the USB stick the removable-media subtest plugs in.
          "-device qemu-xhci,id=xhci"
        ];
        memorySize = 4096;
        cores = 2;
      };

      users.users.alice = {
        isNormalUser = true;
        password = "alice";
      };
      programs.orchard = {
        enable = true;
        user = "alice";
        # A patched Hyprland is a local build; `hyprland-patch-applies`
        # covers the patch.
        hyprlandMinimizePatch = false;
      };
      home-manager = {
        useGlobalPkgs = true;
        sharedModules = [ self.homeManagerModules.default ];
        users.alice = {
          home.stateVersion = "25.05";
          programs.orchard = {
            enable = true;
            terminal = "foot";
          };
        };
      };
      environment.systemPackages = [
        pkgs.foot
        pkgs.jq
        pkgs.libsecret
        # A GTK 4 app for the Appearance screenshot.
        pkgs.zenity
        pkgs.libnotify
      ];
    };

  testScript = ''
    import json, shlex, subprocess

    def as_user(user, cmd):
        uid = machine.succeed(f"id -u {user}").strip()
        # The user's own session bus: without it, D-Bus clients like
        # secret-tool autolaunch a private bus (and a second keyring daemon).
        env = f"XDG_RUNTIME_DIR=/run/user/{uid} DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/{uid}/bus"
        # hyprctl needs the instance; the user runs exactly one.
        sig = f"HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/{uid}/hypr | head -1)"
        # Exported, so every command of a pipeline sees them.
        return f"su {user} -s /bin/sh -c {shlex.quote(f'export {env} {sig}; {cmd}')}"

    def clients():
        return json.loads(machine.succeed(as_user("alice", "hyprctl clients -j")))

    def settings_close():
        machine.succeed(as_user("alice", "qs ipc --any-display call settings close"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .title != \"System Settings\")'", timeout=30)

    def dispatch(lua):
        out = machine.succeed(as_user("alice", f"hyprctl dispatch {shlex.quote(lua)}"))
        assert out.strip() == "ok", out

    machine.wait_for_unit("greetd.service")

    with subtest("greeter shows its layer"):
        machine.wait_until_succeeds(as_user("greeter", "hyprctl layers") + " | grep -q orchard-greeter", timeout=180)
        machine.sleep(5)
        machine.screenshot("greeter")

    # Dock settings from before the settings model, for the migration check.
    machine.succeed("install -d -o alice -g users /home/alice/.local /home/alice/.local/state /home/alice/.local/state/orchard")
    machine.succeed("echo '{\"pins\": [\"foot\"], \"magnify\": false, \"autohide\": false, \"iconSize\": 40}' > /home/alice/.local/state/orchard/dock.json")
    machine.succeed("chown alice /home/alice/.local/state/orchard/dock.json")

    with subtest("a typed password starts the session and its shell"):
        # The crash check below looks only at what happens from here on.
        login_cursor = machine.succeed("journalctl -n0 --show-cursor --no-pager").split("cursor: ")[-1].strip()
        machine.send_chars("alice\n")
        machine.wait_until_succeeds(as_user("alice", "hyprctl layers") + " | grep -q orchard-bar", timeout=240)
        layers = machine.succeed(as_user("alice", "hyprctl layers"))
        for ns in ["orchard-bar", "orchard-dock"]:
            assert ns in layers, f"{ns} missing:\n{layers}"
        # su's environment has no WAYLAND_DISPLAY to match the shell by.
        ipc = machine.succeed(as_user("alice", "qs ipc --any-display show"))
        assert "spotlight" in ipc, ipc
        machine.screenshot("session")

    def keyring_unlocked():
        # The login keyring PAM created at the first login, unlocked: a
        # secret round-trips with no prompt (a locked keyring would ask, and
        # nothing here answers).
        # Not a busctl read of the collection's Locked property: without a
        # secret-service session of its own, that makes gnome-keyring-daemon
        # abort ("gkd_secret_service_get_pkcs11_session: assertion 'client'
        # failed"), and the restarted daemon has no unlocked login keyring.
        machine.wait_until_succeeds(as_user("alice", "echo s3cret | timeout 20 secret-tool store --label=orchard-test app orchard-test"), timeout=90)
        assert machine.succeed(as_user("alice", "timeout 20 secret-tool lookup app orchard-test")).strip() == "s3cret"

    with subtest("the login password unlocks the keyring"):
        keyring_unlocked()

    with subtest("window actions run over dispatch"):
        dispatch('hl.dsp.exec_cmd("foot")')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"foot\")'", timeout=60)
        addr = next(c["address"] for c in clients() if c["class"] == "foot")
        # The same shape lib/hypr.js builds: one function, calls in order.
        dispatch(f'function() orchard.park("address:{addr}", "minimized") end')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + f" | jq -e 'any(.[]; .address == \"{addr}\" and .workspace.name == \"special:minimized\")'", timeout=30)
        dispatch(f'function() orchard.restore("address:{addr}", 1) end')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + f" | jq -e 'any(.[]; .address == \"{addr}\" and .workspace.id == 1)'", timeout=30)

    def foots():
        return [c["address"] for c in clients() if c["class"] == "foot"]

    def wait_foots(n):
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + f" | jq -e '[.[] | select(.class == \"foot\")] | length == {n}'", timeout=60)

    with subtest("Cmd+W closes the front window, Cmd+Q every window of its app"):
        # One foot is open from the subtest above.
        dispatch('hl.dsp.exec_cmd("foot")')
        wait_foots(2)
        dispatch(f'function() orchard.focus("address:{foots()[0]}") end')
        machine.send_key("meta_l-w")
        wait_foots(1)
        dispatch('hl.dsp.exec_cmd("foot")')
        wait_foots(2)
        dispatch(f'function() orchard.focus("address:{foots()[0]}") end')
        machine.send_key("meta_l-q")
        wait_foots(0)

    with subtest("Force Quit: Cmd+Option+Esc, then SIGTERM and SIGKILL"):
        # Only the foot below: close any left from earlier subtests.
        dispatch('function() orchard.quit("foot") end')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"foot\")'", timeout=30)
        dispatch('hl.dsp.exec_cmd("foot")')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"foot\")'", timeout=60)
        machine.send_key("meta_l-alt-esc")
        machine.wait_until_succeeds(as_user("alice", "hyprctl layers") + " | grep -q orchard-forcequit", timeout=30)
        machine.sleep(2)
        machine.screenshot("forcequit")
        # The front app is picked; Return asks, Return again force-quits.
        machine.send_key("ret")
        machine.sleep(1)
        machine.screenshot("forcequit-confirm")
        # Hang it: a stopped process leaves SIGTERM pending, so only the
        # SIGKILL escalation ends it.
        machine.succeed("kill -STOP $(pgrep -u alice -x foot)")
        machine.send_key("ret")
        machine.wait_until_fails(as_user("alice", "hyprctl layers") + " | grep -q orchard-forcequit", timeout=30)
        machine.sleep(1)
        machine.succeed("pgrep -u alice -x foot")
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"foot\")'", timeout=30)
        machine.fail("pgrep -u alice -x foot")

    with subtest("a USB stick shows up in gio and mounts without a password"):
        # A FAT image, hot-plugged as a removable USB disk.
        img = machine.state_dir / "stick.img"
        subprocess.run(["${pkgs.dosfstools}/bin/mkfs.vfat", "-n", "ORCHARD", "-C", str(img), "8192"], check=True)
        machine.send_monitor_command(f"drive_add 0 if=none,id=stick,format=raw,file={img}")
        machine.send_monitor_command("device_add usb-storage,bus=xhci.0,drive=stick,removable=on")
        machine.wait_for_file("/dev/disk/by-label/ORCHARD")
        # Run gio inside the session, so it gets the session's environment
        # and bus, as Nautilus does. `gio mount -d` wants the device node,
        # not a /dev/disk symlink.
        dispatch('hl.dsp.exec_cmd("gio mount -l > /tmp/gio-list 2>&1")')
        machine.wait_until_succeeds("grep -q ORCHARD /tmp/gio-list", timeout=60)
        dispatch('hl.dsp.exec_cmd("gio mount -d $(readlink -f /dev/disk/by-label/ORCHARD) > /tmp/gio-mount 2>&1")')
        try:
            machine.wait_until_succeeds("findmnt /run/media/alice/ORCHARD", timeout=30)
        finally:
            print(machine.execute("cat /tmp/gio-list /tmp/gio-mount")[1])

    with subtest("Low Power Mode switches power-profiles-daemon's profile"):
        # The same bus check the Battery pane runs before showing the toggle.
        machine.succeed(as_user("alice", "busctl --system --no-pager status net.hadess.PowerProfiles"))
        # From inside the session, as the toggle does: no password asked.
        dispatch('hl.dsp.exec_cmd("powerprofilesctl set power-saver")')
        machine.wait_until_succeeds("test \"$(powerprofilesctl get)\" = power-saver", timeout=30)
        machine.succeed(as_user("alice", "qs ipc --any-display call settings open battery"))
        machine.sleep(3)
        machine.screenshot("battery")
        machine.succeed("powerprofilesctl set balanced")

    with subtest("Spaces: Cmd+Option+arrows/digits switch, with Shift the window follows"):
        def active_ws():
            return json.loads(machine.succeed(as_user("alice", "hyprctl activeworkspace -j")))["id"]
        def wait_ws(n):
            machine.wait_until_succeeds(as_user("alice", "hyprctl activeworkspace -j") + f" | jq -e '.id == {n}'", timeout=30)
        def foot_on(ws):
            # Exactly one foot on Desktop `ws`.
            machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + f" | jq -e '[.[] | select(.class == \"foot\" and .workspace.id == {ws})] | length == 1'", timeout=60)
        # One foot on each of Desktops 1 and 2 (earlier subtests quit theirs).
        dispatch('function() orchard.quit("foot") end')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"foot\")'", timeout=30)
        for ws in (1, 2):
            dispatch(f"function() orchard.workspace({ws}) end")
            wait_ws(ws)
            dispatch('hl.dsp.exec_cmd("foot")')
            foot_on(ws)
        machine.send_key("meta_l-alt-left")
        wait_ws(1)
        # No wrap at the ends, as on macOS.
        machine.send_key("meta_l-alt-left")
        machine.sleep(1)
        assert active_ws() == 1
        machine.send_key("meta_l-alt-2")
        wait_ws(2)
        machine.send_key("meta_l-alt-1")
        wait_ws(1)
        # Desktop 1's foot goes to Desktop 2, and the view with it.
        machine.send_key("meta_l-alt-shift-right")
        wait_ws(2)
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e '[.[] | select(.class == \"foot\")] | length == 2 and all(.workspace.id == 2)'", timeout=30)

    with subtest("Night Shift: hyprsunset runs, orchard-nightshift switches it"):
        # Control Centre's button sits on the Display card, which needs a
        # backlight this VM doesn't have; the tint itself never reaches
        # QEMU's screendump. So only the command is checked here.
        machine.wait_until_succeeds("pgrep -u alice -x hyprsunset", timeout=60)
        def night(arg):
            # Inside the session, as Control Centre runs it.
            machine.succeed("rm -f /tmp/night")
            dispatch(f'hl.dsp.exec_cmd("orchard-nightshift {arg} > /tmp/night 2>&1; echo rc=$? >> /tmp/night")')
            machine.wait_until_succeeds("grep -q rc= /tmp/night", timeout=30)
            return machine.succeed("cat /tmp/night")
        assert "off" in night("status"), machine.succeed("cat /tmp/night")
        night("on")
        assert "on\nrc=0" in night("status"), machine.succeed("cat /tmp/night")
        night("off")
        assert "off\nrc=0" in night("status"), machine.succeed("cat /tmp/night")

    with subtest("printing: CUPS answers locally, discovery runs"):
        machine.wait_until_succeeds("lpstat -r | grep -q 'scheduler is running'", timeout=60)
        machine.wait_for_unit("avahi-daemon.service")
        machine.wait_for_unit("cups-browsed.service")
        # Local only: IPP listens on the loopback and nowhere else.
        machine.succeed("ss -Hltn 'sport = :631' | grep -qE '127.0.0.1|\\[::1\\]'")
        machine.fail("ss -Hltn 'sport = :631' | grep -vE '127.0.0.1|\\[::1\\]'")

    with subtest("Notification Centre shows the Calendar widget"):
        machine.succeed(as_user("alice", "qs ipc --any-display call notifications toggle"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl layers") + " | grep -q orchard-notifcentre", timeout=30)
        machine.sleep(2)
        machine.screenshot("calendar")
        machine.succeed(as_user("alice", "qs ipc --any-display call notifications toggle"))

    with subtest("privacy: the orange dot shows while an app records"):
        def orange_in_bar(name):
            machine.screenshot(name)
            shot = machine.out_dir / f"{name}.png"
            # The menu bar's right end, as pixels; the dot is macOS orange.
            txt = subprocess.run(["${pkgs.imagemagick}/bin/magick", str(shot), "-crop", "500x30+780+0", "txt:-"],
                                 check=True, capture_output=True, text=True).stdout
            return "#FF9F0A" in txt.upper()
        # A virtual microphone (Quickshell types nodes by their exact
        # media.class, so "Audio/Source").
        machine.succeed(as_user("alice", "pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=fakemic media.class=Audio/Source object.linger=true audio.position=[FL FR] }'"))
        assert not orange_in_bar("privacy-idle")
        dispatch('hl.dsp.exec_cmd("pw-record --target fakemic /tmp/rec.wav")')
        machine.wait_until_succeeds(as_user("alice", "pw-link -l") + " | grep -q fakemic", timeout=30)
        machine.sleep(2)
        assert orange_in_bar("privacy-mic")
        machine.succeed("pkill -u alice -x pw-record")
        machine.wait_until_fails(as_user("alice", "pw-link -l") + " | grep -q fakemic", timeout=30)
        machine.sleep(2)
        assert not orange_in_bar("privacy-done")

    with subtest("settings: migrated, set over IPC, a changed default wins"):
        conf = "/home/alice/.config/orchard"
        def pref(args):
            return machine.succeed(as_user("alice", f"qs ipc --any-display call preferences {args}")).strip()
        def overrides():
            return json.loads(machine.succeed(f"cat {conf}/overrides.json"))["values"]
        def dock_height():
            layers = json.loads(machine.succeed(as_user("alice", "hyprctl layers -j")))
            hs = [l["h"] for mon in layers.values() for lvl in mon["levels"].values() for l in lvl if l["namespace"] == "orchard-dock"]
            assert len(hs) == 1, layers
            return hs[0]
        # The old dock.json moved over; values equal to the defaults didn't.
        machine.wait_until_succeeds(f"test -s {conf}/overrides.json", timeout=30)
        o = overrides()
        assert o["dock.pins"]["value"] == ["foot"], o
        assert o["dock.iconSize"] == {"value": 40, "over": 48}, o
        assert "dock.magnify" not in o, o
        assert pref("get dock.iconSize") == "40"
        h40 = dock_height()
        assert pref("set dock.iconSize 56") == "ok"
        assert pref("set dock.iconSize true").startswith("error")
        machine.wait_until_succeeds(f"grep -q 56 {conf}/overrides.json", timeout=30)
        machine.wait_until_succeeds(as_user("alice", "hyprctl layers -j") + f" | jq -e '[.. | objects | select(.namespace? == \"orchard-dock\") | .h] | .[0] > {h40}'", timeout=30)
        exported = pref("exportNix")
        assert "dock.iconSize = 56;" in exported and "dock.pins = [ \"foot\" ];" in exported, exported
        # System Settings > General's Export to Nix: saved and copied.
        assert pref("saveExport") == f"{conf}/overrides.nix"
        machine.wait_until_succeeds(f"grep -qx '  dock.iconSize = 56;' {conf}/overrides.nix", timeout=30)
        machine.succeed("rm -f /tmp/paste")
        dispatch('hl.dsp.exec_cmd("wl-paste > /tmp/paste")')
        machine.wait_until_succeeds("grep -q 'dock.iconSize = 56;' /tmp/paste", timeout=30)
        machine.succeed(as_user("alice", "qs ipc --any-display call settings open general"))
        machine.sleep(3)
        # The group is at the bottom of the pane: scroll down to it.
        for _ in range(6):
            machine.send_monitor_command("mouse_move 0 0 -5")
        machine.sleep(2)
        machine.screenshot("general-export")
        settings_close()
        # Setting the default removes the override.
        pref("reset dock.pins")
        machine.wait_until_succeeds(f"! grep -q dock.pins {conf}/overrides.json", timeout=30)
        # A new default for iconSize: the override (made over 48) is
        # dropped after a restart, and the value is the new default.
        # home-manager's defaults.json is a store link: swap in a file with a
        # new default (as a rebuild would), then put the link back.
        nix_defaults = machine.succeed(f"readlink {conf}/defaults.json").strip()
        assert json.loads(machine.succeed(f"cat {conf}/defaults.json"))["values"]["dock.iconSize"] == 48
        machine.succeed(as_user("alice", f"rm {conf}/defaults.json && echo '{{\"version\": 1, \"values\": {{\"dock.iconSize\": 64}}}}' > {conf}/defaults.json"))
        machine.succeed(as_user("alice", "systemctl --user restart quickshell"))
        machine.wait_until_succeeds(as_user("alice", "qs ipc --any-display call preferences get dock.iconSize") + " | grep -qx 64", timeout=60)
        machine.wait_until_succeeds(f"! grep -q dock.iconSize {conf}/overrides.json", timeout=30)
        machine.succeed(as_user("alice", f"ln -sf {nix_defaults} {conf}/defaults.json"))
        machine.succeed(as_user("alice", "systemctl --user restart quickshell"))
        machine.wait_until_succeeds(as_user("alice", "qs ipc --any-display call preferences get dock.iconSize") + " | grep -qx 48", timeout=60)
        machine.wait_until_succeeds(as_user("alice", "hyprctl layers") + " | grep -q orchard-dock", timeout=60)

    with subtest("settings: keyboard and trackpad keys reach Hyprland"):
        def opt(name):
            # hyprctl's spelling for a Lua key; the JSON names the value by type.
            out = ""
            for spelling in [f"input:{name.replace('.', ':')}", f"input.{name}"]:
                rc, out = machine.execute(as_user("alice", f"hyprctl getoption {spelling} -j"))
                if rc == 0 and out.strip().startswith("{"):
                    j = json.loads(out)
                    for k in ["int", "float", "bool"]:
                        if k in j:
                            return j[k]
                    return j
            raise Exception(f"no getoption for {name}: {out}")
        def wait_opt(name, want):
            got = None
            for _ in range(30):
                got = opt(name)
                if got == want or (isinstance(got, float) and abs(got - want) < 1e-6):
                    return
                machine.sleep(1)
            raise Exception(f"{name}: {got!r}, want {want!r}")
        layout = machine.succeed(as_user("alice", "hyprctl getoption input:kb_layout"))
        wait_opt("repeat_rate", 25)
        assert pref("set keyboard.repeatRate 40") == "ok"
        assert pref("set pointer.speed 0.5") == "ok"
        assert pref("set trackpad.tapToClick false") == "ok"
        wait_opt("repeat_rate", 40)
        wait_opt("sensitivity", 0.5)
        wait_opt("touchpad.tap_to_click", 0)
        # A partial hl.config leaves the rest of the input block alone.
        assert machine.succeed(as_user("alice", "hyprctl getoption input:kb_layout")) == layout
        # A reload puts back hyprland.lua's values; the shell re-applies.
        machine.succeed(as_user("alice", "hyprctl reload"))
        machine.sleep(3)
        wait_opt("repeat_rate", 40)
        wait_opt("touchpad.tap_to_click", 0)
        for pane in ["keyboard", "trackpad"]:
            machine.succeed(as_user("alice", f"qs ipc --any-display call settings open {pane}"))
            machine.sleep(3)
            machine.screenshot(f"settings-{pane}")
        settings_close()
        pref("reset keyboard.repeatRate")
        wait_opt("repeat_rate", 25)

    with subtest("settings: idle timers and Night Shift reach their daemons, locked keys refuse"):
        state = "/home/alice/.local/state/orchard"
        run = "/run/user/" + machine.succeed("id -u alice").strip() + "/orchard"
        def pid(name):
            return machine.succeed(f"pgrep -u alice -x {name}").strip()
        def wait_file(path, want):
            machine.wait_until_succeeds(f"test \"$(cat {path})\" = {shlex.quote(want)}", timeout=60)
        def wait_new_pid(name, old):
            # The unit was restarted: a new process of the daemon.
            machine.wait_until_succeeds(f"pgrep -u alice -x {name} | grep -vx {old}", timeout=60)
        def has(path, pattern):
            machine.wait_until_succeeds(f"grep -qE {shlex.quote(pattern)} {path}", timeout=60)
        def lacks(path, pattern):
            machine.wait_until_succeeds(f"! grep -qE {shlex.quote(pattern)} {path}", timeout=60)

        # Nothing is written while the values are the Nix ones.
        machine.wait_until_succeeds("pgrep -u alice -x hypridle", timeout=60)
        machine.fail(f"test -e {state}/idle")
        has(f"{run}/hypridle.conf", "^ *timeout *= *300$")

        # A timer: the file, then a restarted hypridle with the new config.
        old = pid("hypridle")
        assert pref("set idle.lockAfter 600") == "ok"
        wait_file(f"{state}/idle", "270 600 305")
        wait_new_pid("hypridle", old)
        has(f"{run}/hypridle.conf", "^ *timeout *= *600$")
        lacks(f"{run}/hypridle.conf", "^ *timeout *= *300$")
        # 0 is never: its listener is left out.
        old = pid("hypridle")
        assert pref("set idle.dimAfter 0") == "ok"
        wait_file(f"{state}/idle", "0 600 305")
        wait_new_pid("hypridle", old)
        lacks(f"{run}/hypridle.conf", "^ *timeout *= *270$")
        has(f"{run}/hypridle.conf", "^ *timeout *= *305$")
        assert pref("set idle.dimAfter '\"soon\"'").startswith("error")
        pref("reset idle.dimAfter")
        pref("reset idle.lockAfter")
        wait_file(f"{state}/idle", "270 300 305")
        has(f"{run}/hypridle.conf", "^ *timeout *= *270$")

        # Night Shift: the schedule restarts hyprsunset, the temperature doesn't.
        sunset = f"{run}/sunset/hypr/hyprsunset.conf"
        machine.wait_until_succeeds("pgrep -u alice -x hyprsunset", timeout=60)
        old = pid("hyprsunset")
        assert pref("set nightShift.from '\"21:15\"'") == "ok"
        assert pref("set nightShift.to '\"06:45\"'") == "ok"
        machine.sleep(3)
        assert pid("hyprsunset") == old, "the schedule is off: no restart"
        assert pref("set nightShift.schedule true") == "ok"
        wait_file(f"{state}/nightshift", "4000 21:15 06:45")
        wait_new_pid("hyprsunset", old)
        has(sunset, "time *= *21:15")
        has(sunset, "temperature *= *4000")
        has(sunset, "time *= *06:45")
        old = pid("hyprsunset")
        assert pref("set nightShift.temperature 3000") == "ok"
        wait_file(f"{state}/nightshift", "3000 21:15 06:45")
        machine.sleep(3)
        assert pid("hyprsunset") == old, "a temperature change restarted hyprsunset"
        # The export keeps the schedule's three keys together.
        out = pref("exportNix")
        assert 'nightShift.schedule = { from = "21:15"; to = "06:45"; };' in out, out
        assert "nightShift.temperature = 3000;" in out, out
        for k in ["schedule", "from", "to", "temperature"]:
            pref(f"reset nightShift.{k}")
        wait_file(f"{state}/nightshift", "4000 - -")
        lacks(sunset, "time")

        # Locked keys: an override is dropped, set refuses, the pane says so.
        assert pref("set idle.lockAfter 600") == "ok"
        wait_file(f"{state}/idle", "270 600 305")
        nix_defaults = machine.succeed(f"readlink {conf}/defaults.json").strip()
        machine.succeed(as_user("alice", f"rm {conf}/defaults.json && echo '{{\"version\": 1, \"values\": {{}}, \"locked\": [\"idle.*\"]}}' > {conf}/defaults.json"))
        # Like the iconSize default above: read at the shell's start.
        machine.succeed(as_user("alice", "systemctl --user restart quickshell"))
        machine.wait_until_succeeds(as_user("alice", "qs ipc --any-display call preferences get idle.lockAfter") + " | grep -qx 300", timeout=60)
        machine.wait_until_succeeds(f"! grep -q idle.lockAfter {conf}/overrides.json", timeout=30)
        assert pref("set idle.lockAfter 120").startswith("error")
        assert pref("get idle.lockAfter") == "300"
        assert pref("set dock.magnify true") == "ok", "only idle.* is locked"
        pref("reset dock.magnify")
        machine.succeed(as_user("alice", "qs ipc --any-display call settings open battery"))
        machine.sleep(3)
        machine.screenshot("settings-battery-locked")
        settings_close()
        # Unlocked again: it can be set.
        machine.succeed(as_user("alice", f"ln -sf {nix_defaults} {conf}/defaults.json"))
        machine.succeed(as_user("alice", "systemctl --user restart quickshell"))
        machine.wait_until_succeeds(as_user("alice", "qs ipc --any-display call preferences set idle.lockAfter 120") + " | grep -qx ok", timeout=60)
        pref("reset idle.lockAfter")
        machine.succeed(as_user("alice", "qs ipc --any-display call settings open displays"))
        machine.sleep(3)
        machine.screenshot("settings-displays")
        settings_close()

    with subtest("settings: Appearance reaches dconf, GTK, Qt, the portal and the cursor"):
        cfg = "/home/alice/.config"
        def dconf(key):
            return machine.succeed(as_user("alice", f"dconf read /org/gnome/desktop/{key}")).strip()
        def wait_dconf(key, want):
            machine.wait_until_succeeds(as_user("alice", f"dconf read /org/gnome/desktop/{key}") + f" | grep -qxF {shlex.quote(want)}", timeout=30)
        def portal_scheme():
            out = machine.succeed(as_user("alice", "busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings ReadOne ss org.freedesktop.appearance color-scheme"))
            return out.split()[-1]
        # The shell applied the Nix defaults at start, as plain files.
        wait_dconf("interface/color-scheme", "'prefer-dark'")
        assert dconf("interface/gtk-theme") == "'WhiteSur-Dark'"
        assert dconf("interface/font-name") == "'Inter 11'"
        assert dconf("wm/preferences/button-layout") == "'close,minimize,maximize:'"
        machine.succeed(f"test -f {cfg}/gtk-4.0/gtk.css && test ! -L {cfg}/gtk-4.0/gtk.css")
        machine.succeed(f"grep -q 'WhiteSur-Dark/gtk-4.0' {cfg}/gtk-4.0/gtk.css")
        machine.succeed(f"grep -qx 'theme=WhiteSurDark' {cfg}/Kvantum/kvantum.kvconfig")
        machine.succeed(f"grep -qx 'icon_theme=WhiteSur-dark' {cfg}/qt6ct/qt6ct.conf")
        machine.succeed(f"grep -qx 'font-family = \"JetBrainsMono NFM\"' {cfg}/ghostty/orchard-font")
        assert portal_scheme() == "1", portal_scheme()
        # Everything at once, as System Settings would.
        assert pref("set appearance.mode '\"light\"'") == "ok"
        assert pref("set appearance.cursor.style '\"white\"'") == "ok"
        assert pref("set appearance.cursor.size 32") == "ok"
        assert pref("set appearance.fonts.sans '\"DejaVu Sans\"'") == "ok"
        assert pref("set appearance.fonts.size 13") == "ok"
        assert pref("set appearance.buttons '\"right\"'") == "ok"
        assert pref("set appearance.fonts.sans '\"a,b\"'").startswith("error")
        wait_dconf("interface/color-scheme", "'prefer-light'")
        wait_dconf("interface/font-name", "'DejaVu Sans 13'")
        wait_dconf("wm/preferences/button-layout", "':minimize,maximize,close'")
        assert dconf("interface/gtk-theme") == "'WhiteSur-Light'"
        assert dconf("interface/icon-theme") == "'WhiteSur-light'"
        assert dconf("interface/cursor-theme") == "'macOS-White'"
        assert dconf("interface/cursor-size") == "32"
        machine.succeed(f"grep -q 'WhiteSur-Light/gtk-4.0' {cfg}/gtk-4.0/gtk.css")
        machine.succeed(f"grep -qx 'theme=WhiteSur' {cfg}/Kvantum/kvantum.kvconfig")
        machine.succeed(f"grep -qx 'general=\"DejaVu Sans,13,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\"' {cfg}/qt6ct/qt6ct.conf")
        env = machine.succeed(as_user("alice", "systemctl --user show-environment"))
        assert "XCURSOR_THEME=macOS-White" in env and "XCURSOR_SIZE=32" in env, env
        # libadwaita apps and Ghostty read the scheme from the portal.
        machine.wait_until_succeeds(as_user("alice", "busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings ReadOne ss org.freedesktop.appearance color-scheme") + " | grep -q ' 2$'", timeout=30)
        dispatch('hl.dsp.exec_cmd("zenity --info --text=Appearance")')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"zenity\")'", timeout=60)
        machine.sleep(3)
        machine.screenshot("appearance-light-app")
        dispatch('hl.dsp.exec_cmd("pkill zenity")')
        machine.succeed(as_user("alice", "qs ipc --any-display call settings open appearance"))
        machine.sleep(3)
        machine.screenshot("settings-appearance")
        settings_close()
        for k in ["mode", "cursor.style", "cursor.size", "fonts.sans", "fonts.size", "buttons"]:
            pref(f"reset appearance.{k}")
        wait_dconf("interface/color-scheme", "'prefer-dark'")
        wait_dconf("interface/font-name", "'Inter 11'")
        machine.succeed(f"grep -q 'WhiteSur-Dark/gtk-4.0' {cfg}/gtk-4.0/gtk.css")

    with subtest("light mode: the shell's surfaces follow, with the accent"):
        def ipc(args):
            machine.succeed(as_user("alice", f"qs ipc --any-display call {args}"))
        def shot(name):
            machine.sleep(2)
            machine.screenshot(name)
        assert pref("set appearance.mode '\"light\"'") == "ok"
        assert pref("set appearance.accent '\"purple\"'") == "ok"
        # Apps get the purple WhiteSur variant.
        wait_dconf("interface/gtk-theme", "'WhiteSur-Light-purple'")
        machine.wait_until_succeeds(f"grep -q 'WhiteSur-Light-purple/gtk-4.0' {cfg}/gtk-4.0/gtk.css", timeout=30)
        # Folders: WhiteSur's icons in the accent.
        wait_dconf("interface/icon-theme", "'WhiteSur-purple-light'")
        machine.succeed(as_user("alice", "test -f $HOME/.nix-profile/share/icons/WhiteSur-purple-light/places/scalable/folder.svg"))
        # libadwaita's own accent, which it reads only from the settings
        # portal (GNOME's backend): an RGB triple.
        wait_dconf("interface/accent-color", "'purple'")
        machine.wait_until_succeeds(as_user("alice", "busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Settings ReadOne ss org.freedesktop.appearance accent-color") + " | grep -q '^v (ddd) '", timeout=30)
        # A GTK 4 entry, started as UWSM starts apps (a systemd user unit):
        # its focus ring and selected text take the accent.
        machine.succeed(as_user("alice", "systemd-run --user --unit=accent-probe zenity --entry --text=Accent --entry-text=purple"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"zenity\")'", timeout=60)
        shot("light-app-accent")
        machine.succeed(as_user("alice", "systemctl --user stop accent-probe"))
        # Nautilus: WhiteSur's stylesheet over libadwaita's, the accent and
        # the purple folders.
        machine.succeed(as_user("alice", "mkdir -p $HOME/Documents $HOME/Music && systemd-run --user --unit=nautilus-probe nautilus --new-window"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"org.gnome.Nautilus\")'", timeout=60)
        # Until the folder view has loaded.
        machine.sleep(8)
        shot("light-nautilus")
        machine.succeed(as_user("alice", "systemctl --user stop nautilus-probe"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"org.gnome.Nautilus\")'", timeout=30)
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"zenity\")'", timeout=30)
        dispatch('hl.dsp.exec_cmd("pkill zenity")')
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'all(.[]; .class != \"zenity\")'", timeout=30)
        machine.succeed(as_user("alice", "notify-send -a Orchard 'Light mode' 'A banner and a Notification Centre card'"))
        shot("light-desktop")
        # An empty picker (the tiles); three quotes are two in Nix.
        ipc("controlcentre open '''")
        shot("light-controlcentre")
        ipc("controlcentre close")
        ipc("applemenu open")
        shot("light-applemenu")
        ipc("applemenu close")
        ipc("spotlight toggle")
        machine.sleep(1)
        machine.send_chars("foo")
        shot("light-spotlight")
        machine.send_key("esc")
        ipc("notifications toggle")
        shot("light-notifications")
        ipc("notifications toggle")
        ipc("settings open appearance")
        shot("light-settings")
        settings_close()
        ipc("forcequit open")
        shot("light-forcequit")
        machine.send_key("esc")
        # Auto by the clock: light from just before now to just after.
        now = machine.succeed("date +%H:%M").strip()
        h, m = map(int, now.split(":"))
        before = f"{(h * 60 + m - 1) // 60 % 24:02d}:{(h * 60 + m - 1) % 60:02d}"
        after = f"{(h * 60 + m + 2) // 60 % 24:02d}:{(h * 60 + m + 2) % 60:02d}"
        assert pref("set appearance.mode '\"dark\"'") == "ok"
        wait_dconf("interface/color-scheme", "'prefer-dark'")
        assert pref(f"set appearance.auto.light '\"{before}\"'") == "ok"
        assert pref(f"set appearance.auto.dark '\"{after}\"'") == "ok"
        assert pref("set appearance.mode '\"auto\"'") == "ok"
        wait_dconf("interface/color-scheme", "'prefer-light'")
        # ...and dark once the light span ends, without being touched.
        machine.wait_until_succeeds(as_user("alice", "dconf read /org/gnome/desktop/interface/color-scheme") + " | grep -qxF \"'prefer-dark'\"", timeout=240)
        # Nautilus in dark: WhiteSur-Dark-purple and the dark folders.
        wait_dconf("interface/gtk-theme", "'WhiteSur-Dark-purple'")
        machine.succeed(as_user("alice", "systemd-run --user --unit=nautilus-dark nautilus --new-window"))
        machine.wait_until_succeeds(as_user("alice", "hyprctl clients -j") + " | jq -e 'any(.[]; .class == \"org.gnome.Nautilus\")'", timeout=60)
        machine.sleep(8)
        shot("dark-nautilus")
        machine.succeed(as_user("alice", "systemctl --user stop nautilus-dark"))
        # Light for the lock screen below.
        assert pref("set appearance.mode '\"light\"'") == "ok"
        wait_dconf("interface/color-scheme", "'prefer-light'")

    with subtest("the greeter left no crashed services behind"):
        # Its Hyprland used to start graphical-session.target as `greeter`;
        # the portals and polkit agent then crashed at the hand-off.
        # From the login on: gvfsd-fuse sometimes segfaults at boot while
        # home-manager activates (before any session), which is not this.
        rc, crashed = machine.execute(f"journalctl --after-cursor={shlex.quote(login_cursor)} --no-pager | grep -E -B3 'terminated abnormally|code=dumped'")
        assert rc != 0, crashed

    with subtest("lock and unlock"):
        machine.succeed("loginctl lock-sessions")
        machine.wait_until_succeeds("pgrep -u alice -f 'quickshell/lock.qml'", timeout=120)
        machine.sleep(5)
        machine.screenshot("locked")
        machine.send_chars("alice\n")
        # Unlocked through PAM, not gone by a crash.
        machine.wait_until_succeeds("journalctl -b | grep -q 'Wayland session got unlocked'", timeout=120)
        machine.wait_until_fails("pgrep -u alice -f 'quickshell/lock.qml'", timeout=30)
        keyring_unlocked()
  '';
}
