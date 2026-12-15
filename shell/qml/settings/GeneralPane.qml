pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../lib/about.js" as About
import "../lib/settings.js" as St

// System Settings > General: About (model, chip, memory, versions),
// Storage, Software Update (what this system was built from; NixOS updates
// come from rebuilding the configuration), and the export of settings
// changed here back to Nix.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var df: null
    property var prefs: null
    readonly property int changed: root.prefs ? Object.keys(root.prefs.overrides).length : 0
    property string exported: ""
    property var nixos: St.parseNixosVersion("")

    spacing: Tokens.setSectionGap

    function read(view) {
        try {
            return view.text();
        } catch (e) {
            return "";
        }
    }

    readonly property var model: About.splitModel(read(modelFile))

    function start() {
        if (!root.active)
            return;
        dfProc.running = true;
        versionProc.running = true;
    }
    onActiveChanged: start()
    Component.onCompleted: start()

    FileView {
        id: hostFile
        path: "/proc/sys/kernel/hostname"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: modelFile
        path: "/proc/device-tree/model"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: osFile
        path: "/etc/os-release"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: memFile
        path: "/proc/meminfo"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: kernelFile
        path: "/proc/sys/kernel/osrelease"
        blockLoading: true
        printErrors: false
    }

    // The Nix store holds the system, so its filesystem is the one to show.
    Process {
        id: dfProc
        command: ["df", "-B1", "--output=size,avail", "/nix"]
        stdout: StdioCollector {
            id: dfOut
            onStreamFinished: root.df = St.parseDf(dfOut.text)
        }
    }
    Process {
        id: versionProc
        command: ["nixos-version", "--json"]
        stdout: StdioCollector {
            id: versionOut
            onStreamFinished: root.nixos = St.parseNixosVersion(versionOut.text)
        }
    }

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
    }

    // About: the model large, as About This Mac shows it.
    Column {
        width: parent.width
        spacing: 2
        topPadding: 6
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.model.name
            color: Tokens.textPrimary
            font.family: Tokens.fontFamily
            font.pixelSize: 22
            font.weight: Font.Bold
        }
        Text {
            visible: root.model.detail !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.model.detail
            color: Tokens.textSecondary
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.setCaptionSize
        }
    }

    SettingsGroup {
        title: "About"
        SettingsRow {
            first: true
            title: "Name"
            Value {
                text: About.orDash(root.read(hostFile))
            }
        }
        SettingsRow {
            title: "Chip"
            Value {
                text: St.chipFromDetail(root.model.detail)
            }
        }
        SettingsRow {
            title: "Memory"
            Value {
                text: About.memTotal(root.read(memFile))
            }
        }
        SettingsRow {
            title: "NixOS"
            Value {
                text: About.osVersion(root.read(osFile))
            }
        }
        SettingsRow {
            title: "Kernel"
            Value {
                text: About.orDash(root.read(kernelFile))
            }
        }
    }

    SettingsGroup {
        title: "Storage"
        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 18
            title: "System disk"
            subtitle: St.storageLabel(root.df)
            Rectangle {
                width: 200
                height: 8
                radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: Tokens.trackFill
                Rectangle {
                    width: root.df ? parent.width * (1 - root.df.avail / root.df.size) : 0
                    height: parent.height
                    radius: parent.radius
                    color: Tokens.accent
                }
            }
        }
    }

    SettingsGroup {
        title: "Software Update"
        SettingsRow {
            first: true
            title: "NixOS " + root.nixos.version
            subtitle: "Built " + root.nixos.build
        }
        SettingsRow {
            title: "Software revision"
            Value {
                text: root.nixos.nixpkgs
                font.family: "monospace"
            }
        }
        SettingsRow {
            visible: root.nixos.configuration !== "—"
            height: visible ? Tokens.setRowHeight : 0
            title: "Configuration revision"
            Value {
                text: root.nixos.configuration
                font.family: "monospace"
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "Updates aren't installed from here. NixOS rebuilds the whole system, apps included, from its configuration, so whoever set up this computer updates it: from a terminal with nixos-rebuild switch --upgrade, or for a flake, nix flake update and then nixos-rebuild switch."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }

    SettingsGroup {
        title: "Settings Changed Here"
        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 18
            title: root.changed === 0 ? "None" : root.changed + (root.changed === 1 ? " setting differs" : " settings differ") + " from the configuration"
            subtitle: root.exported !== "" ? "Copied, and saved to " + root.exported : ""
            SettingsButton {
                text: "Export to Nix"
                enabled: root.changed > 0
                onClicked: root.exported = root.prefs.saveExport().replace(Quickshell.env("HOME"), "~")
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "Settings changed here win over the configuration until it changes them. Export to Nix turns them into programs.orchard options."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
