pragma Singleton
import QtQuick

// Per-machine values. The flake module generates a replacement for this file
// from programs.orchard options; these are the defaults.
QtObject {
    // Account the greeter authenticates.
    readonly property string loginUser: ""
    // Name shown in "Log Out <name>…"; falls back to loginUser when empty.
    readonly property string displayName: ""
    // Every account the greeter offers ([{name, displayName}], loginUser
    // first); empty means loginUser alone.
    readonly property var users: []
    // Output with a camera notch ("" = none) and its extent in logical px.
    readonly property string notchOutput: ""
    readonly property int notchLeft: 0
    readonly property int notchRight: 0
    // Local image for the login screen ("" = fetch Bing's picture of the day).
    readonly property string wallpaper: ""
    // Nebula VPN networks ([{name, device}]) from services.nebula.networks.
    readonly property var nebulaNetworks: []
    // Window classes that switch Caffeine on while one is open.
    readonly property var caffeineApps: []
    // Run the polkit agent (administrator password sheet) in the shell.
    readonly property bool polkitAgent: false
}
