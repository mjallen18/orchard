import QtQuick
import Quickshell
import ".."

// The Trash at the Dock's right end: a DockIcon showing the theme's empty or
// full trash icon. Click opens the Trash folder; right-click asks to empty it.
DockIcon {
    id: root

    property bool full: false

    signal emptyRequested

    label: "Trash"
    icon: Quickshell.iconPath(root.full ? "user-trash-full" : "user-trash")
    onClicked: Quickshell.execDetached(["nautilus", "trash:///"])
    onRightClicked: root.emptyRequested()
}
