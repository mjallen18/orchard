{ lib }:
rec {
  # slot (file name the QML loads) -> freedesktop icon name
  slots = {
    battery-charging = "battery-level-100-plugged-in-symbolic";
    battery-full = "battery-level-100-symbolic";
    battery-half = "battery-level-50-symbolic";
    battery-low = "battery-level-10-symbolic";
    bluetooth-connected = "bluetooth-active-symbolic";
    bluetooth-on = "bluetooth-active-symbolic";
    bluetooth-off = "bluetooth-disabled-symbolic";
    bluetooth-unavailable = "bluetooth-hardware-disabled-symbolic";
    focus = "weather-clear-night-symbolic";
    keyboard-brightness = "keyboard-brightness-symbolic";
    sun = "display-brightness-symbolic";
    speaker-0 = "audio-volume-muted-symbolic";
    speaker-muted = "audio-volume-muted-symbolic";
    speaker-1 = "audio-volume-low-symbolic";
    speaker-2 = "audio-volume-medium-symbolic";
    speaker-3 = "audio-volume-high-symbolic";
    # Sound output picker rows.
    output-speakers = "audio-speakers-symbolic";
    output-headphones = "audio-headphones-symbolic";
    output-headset = "audio-headset-symbolic";
    output-display = "video-display-symbolic";
    wifi-1 = "network-wireless-signal-weak-symbolic";
    wifi-2 = "network-wireless-signal-ok-symbolic";
    wifi-3 = "network-wireless-signal-excellent-symbolic";
    wifi-disconnected = "network-wireless-offline-symbolic";
    wifi-off = "network-wireless-disabled-symbolic";
    # Menu-bar VPN indicator and the Control Centre VPN module.
    vpn = "network-vpn-symbolic";
    # System Settings > Network: sidebar and Ethernet rows.
    network = "network-workgroup-symbolic";
    ethernet = "network-wired-symbolic";
  };

  # Collect <slot>.svg for every slot from an installed icon theme, plus the
  # logo and the CC0 icons shipped with the shell. `overrides` maps a
  # slot to an svg path that replaces the theme lookup.
  resolveIcons =
    {
      pkgs,
      package,
      name,
      overrides ? { },
      logo,
    }:
    pkgs.runCommand "orchard-icons" { } ''
      mkdir -p $out
      if [ ! -d "${package}/share/icons/${name}" ]; then
        echo "icon theme '${name}' is not in ${package}/share/icons; set statusIcons.name to one of: $(ls "${package}/share/icons" 2>/dev/null | tr '\n' ' ')"
        exit 1
      fi
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (
          slot: fd:
          if overrides ? ${slot} then
            "cp \"${overrides.${slot}}\" $out/${slot}.svg"
          else
            ''
              found=$(find -L "${package}/share/icons/${name}" -name "${fd}.svg" | sort)
              pick=$(echo "$found" | grep -E '/(symbolic|scalable)/' | head -n1 || true)
              [ -n "$pick" ] || pick=$(echo "$found" | head -n1)
              [ -n "$pick" ] || { echo "icon theme '${name}' has no ${fd}.svg (slot ${slot}); set statusIcons.overrides.${slot}"; exit 1; }
              cp "$pick" $out/${slot}.svg
            ''
        ) slots
      )}
      cp ${logo} $out/apple-logo.svg
      cp ${../shell/qml/icons/control-centre.svg} $out/control-centre.svg
      cp ${../shell/qml/icons/lock.svg} $out/lock.svg
      cp ${../shell/qml/icons/screenshot.svg} $out/screenshot.svg
      cp ${../shell/qml/icons/gear.svg} $out/gear.svg
      cp ${../shell/qml/icons/dock.svg} $out/dock.svg
      cp ${../shell/qml/icons/keyboard.svg} $out/keyboard.svg
      cp ${../shell/qml/icons/appearance.svg} $out/appearance.svg
      cp ${../shell/qml/icons/trackpad.svg} $out/trackpad.svg
      cp ${../shell/qml/icons/bell.svg} $out/bell.svg
      cp ${../shell/qml/icons/caffeine.svg} $out/caffeine.svg
    '';
}
