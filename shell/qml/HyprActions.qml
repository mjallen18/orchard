pragma Singleton
import QtQuick
import Quickshell.Hyprland
import "lib/hypr.js" as H

// Runs the `orchard` window actions of hypr/base.lua over Hyprland's IPC
// socket (no hyprctl process), in order, as one dispatch:
//   HyprActions.run([["restore", address, workspaceId], ["focus", address]])
// Calls that are not well-formed are dropped (lib/hypr.js).
QtObject {
    function run(calls) {
        var code = H.code(calls);
        if (code !== "")
            Hyprland.dispatch(code);
    }
}
