import ".."
import "../lib/appmenu.js" as AppMenuLib

// Drop-down under the app name; look and behaviour come from MenuSurface.
MenuSurface {
    id: root

    property string appClass: ""
    property string appTitle: ""

    model: AppMenuLib.appMenuModel(appClass, appTitle)

    function run(action) {
        open = false;
        HyprActions.run(AppMenuLib.actionCalls(action, appClass));
    }

    onActivated: action => run(action)
    onModelChanged: if (model.length === 0) open = false
}
