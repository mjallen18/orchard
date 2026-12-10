import Quickshell
import ".."
import "../lib/applemenu.js" as AppleLib

// The Apple menu under the logo, at the bar's left edge like macOS.
MenuSurface {
    id: root

    // Account shown in "Log Out <user>…".
    property string user: Settings.displayName !== "" ? Settings.displayName : Settings.loginUser

    anchorX: Tokens.barPaddingX
    model: AppleLib.appleMenuModel(user)

    function toggle() {
        open = !open;
    }

    // Commands run as argv arrays (no shell).
    onActivated: action => {
        if (!action)
            return;
        if (action.about) {
            about.open = true;
        } else if (action.confirm) {
            sheet.pending = action.cmd;
            sheet.title = action.confirm.title;
            sheet.button = action.confirm.button;
            sheet.open = true;
        } else if (action.cmd) {
            Quickshell.execDetached(action.cmd);
        }
    }

    AboutPanel {
        id: about
        screen: root.screen
    }

    ConfirmSheet {
        id: sheet
        property var pending: []
        screen: root.screen
        onConfirmed: Quickshell.execDetached(pending)
    }
}
