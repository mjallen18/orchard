import Quickshell
import ".."
import "../lib/appmenu.js" as AppMenuLib

// Drop-down under the app name; look and behaviour come from MenuSurface.
MenuSurface {
    id: root

    property string appClass: ""
    property string appTitle: ""

    model: AppMenuLib.appMenuModel(appClass, appTitle)

    function toggle() {
        if (model.length === 0)
            open = false;
        else
            open = !open;
    }

    function run(action) {
        open = false;
        var lua = AppMenuLib.actionLua(action, appClass);
        if (lua)
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    onActivated: action => run(action)
    onModelChanged: if (model.length === 0) open = false
}
