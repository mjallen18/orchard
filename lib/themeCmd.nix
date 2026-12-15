# orchard-theme: applies System Settings > Appearance (programs.orchard
# .appearance) to apps. The shell runs it with every theme key
# (shell/qml/lib/prefs.js THEME_ARGS) at start, when one changes and after
# a Hyprland config reload:
#
#   orchard-theme MODE CURSOR-STYLE CURSOR-SIZE SANS MONOSPACE FONT-SIZE BUTTONS ACCENT
#
# MODE is light or dark (the shell resolves Auto).
#
# It owns what home-manager's gtk/qt/cursor modules would otherwise write
# (and rewrite at every activation, undoing the user's choice): the GNOME
# interface keys in dconf, GTK 4's gtk.css, Kvantum's and qtct's configs,
# Ghostty's font include, and the cursor in Hyprland and the systemd user
# environment. GTK 3/4 on Wayland and the settings portal (libadwaita,
# Ghostty's light/dark theme pair) read dconf, so open apps follow at once;
# Qt apps read their files at start.
{
  pkgs,
  hyprctl,
  # WhiteSur's GTK 4 stylesheets in every accent, light and dark, unpacked
  # from their gresources (modules/home.nix).
  gtk4Theme,
}:
pkgs.writeShellApplication {
  name = "orchard-theme";
  runtimeInputs = [
    pkgs.dconf
    pkgs.coreutils
    pkgs.systemd
  ];
  text = ''
    if [ $# -ne 8 ]; then
      echo "usage: orchard-theme MODE CURSOR-STYLE CURSOR-SIZE SANS MONOSPACE FONT-SIZE BUTTONS ACCENT" >&2
      exit 2
    fi
    mode=$1 cursor=$2 cursorSize=$3 sans=$4 mono=$5 size=$6 buttons=$7 accent=$8

    case $mode in
      light) gtk=WhiteSur-Light icons=WhiteSur-light kvantum=WhiteSur scheme=prefer-light ;;
      *) gtk=WhiteSur-Dark icons=WhiteSur-dark kvantum=WhiteSurDark scheme=prefer-dark ;;
    esac
    # WhiteSur's accent variants (its default is macOS blue), and
    # libadwaita's own accent, which it reads only through the settings
    # portal (xdg-desktop-portal-gnome's, see modules/nixos.nix).
    # WhiteSur icons the same way: WhiteSur-purple-light and so on.
    adwAccent=$accent
    case $accent in
      purple | pink | red | orange | yellow | green)
        gtk=$gtk-$accent icons=WhiteSur-$accent-''${icons#WhiteSur-} ;;
      graphite) gtk=$gtk-grey icons=WhiteSur-grey-''${icons#WhiteSur-} adwAccent=slate ;;
      *) adwAccent=blue ;;
    esac
    case $cursor in
      white) cursorTheme=macOS-White ;;
      *) cursorTheme=macOS ;;
    esac
    case $buttons in
      right) layout=":minimize,maximize,close" ;;
      *) layout="close,minimize,maximize:" ;;
    esac
    # Font names come validated (no quotes, commas or backslashes) and sizes
    # as integers, so they go into GVariant and INI text as they are.
    case $cursorSize$size in
      *[!0-9]*) echo "orchard-theme: sizes must be integers" >&2; exit 2 ;;
    esac

    iface=/org/gnome/desktop/interface
    dconf write $iface/color-scheme "'$scheme'"
    dconf write $iface/gtk-theme "'$gtk'"
    dconf write $iface/accent-color "'$adwAccent'"
    dconf write $iface/icon-theme "'$icons'"
    dconf write $iface/cursor-theme "'$cursorTheme'"
    dconf write $iface/cursor-size "$cursorSize"
    dconf write $iface/font-name "'$sans $size'"
    dconf write $iface/monospace-font-name "'$mono $size'"
    dconf write /org/gnome/desktop/wm/preferences/button-layout "'$layout'"

    config=''${XDG_CONFIG_HOME:-$HOME/.config}
    # Replaces the file (or a link an older generation left) atomically.
    put() {
      mkdir -p "$(dirname "$1")"
      cat > "$1.orchard-tmp"
      mv -f "$1.orchard-tmp" "$1"
    }

    # libadwaita ignores gtk-theme and only reads gtk-4.0/gtk.css, on top
    # of its own stylesheet.
    put "$config/gtk-4.0/gtk.css" <<EOF
    @import url("file://${gtk4Theme}/share/themes/$gtk/gtk-4.0/gtk.css");
    EOF

    put "$config/Kvantum/kvantum.kvconfig" <<EOF
    [General]
    theme=$kvantum
    EOF

    # Kvantum is only a style plugin; qtct is the platform theme that carries
    # the icon theme and fonts to Qt apps.
    for qt in qt5ct qt6ct; do
      put "$config/$qt/$qt.conf" <<EOF
    [Appearance]
    custom_palette=false
    icon_theme=$icons
    style=kvantum

    [Fonts]
    fixed="$mono,$size,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    general="$sans,$size,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    EOF
    done

    # Included by Ghostty's config. Empty unless Ghostty's font is Orchard's
    # (ORCHARD_GHOSTTY_FONT=1). A repeated font-family adds a fallback; the
    # empty one clears the list.
    if [ "''${ORCHARD_GHOSTTY_FONT:-}" = 1 ]; then
      put "$config/ghostty/orchard-font" <<EOF
    font-family = ""
    font-family = "$mono"
    EOF
    else
      put "$config/ghostty/orchard-font" </dev/null
    fi

    # Hyprland's own cursor and, for apps started from now on, the
    # environment (UWSM starts apps as systemd user units).
    ${hyprctl} setcursor "$cursorTheme" "$cursorSize" >/dev/null 2>&1 || true
    # Title bars (hyprbars, if loaded) reload once if their mode differs.
    ${hyprctl} eval "if orchard.bars_theme then orchard.bars_theme('$mode') end" >/dev/null 2>&1 || true
    systemctl --user set-environment "XCURSOR_THEME=$cursorTheme" "XCURSOR_SIZE=$cursorSize" || true
  '';
}
