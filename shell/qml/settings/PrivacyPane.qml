pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../controlcentre"
import ".."
import "../services"
import "../lib/security.js" as S

// System Settings > Privacy & Security. What apps are capturing right now
// (the same PipeWire view as the menu bar's dots), a few read-only facts
// about this machine (disk encryption, firewall, screen lock, fingerprint),
// and the answers apps were given when a portal asked for the camera, the
// microphone, location, screen capture or background activity, each of
// which can be forgotten so the portal asks again. Nothing here switches a
// device off or changes the system.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    property var permissions: S.parsePermissions("")
    property var encrypted: []
    property string firewall: "none"
    property var fingerprint: ({ sensor: false, fingers: [] })
    property bool facts: false
    readonly property var withApps: root.permissions.filter(c => c.apps.length > 0)

    spacing: Tokens.setSectionGap

    function refresh() {
        if (!perms.running)
            perms.running = true;
    }
    function remove(c, app) {
        var argv = S.removeArgs(c.table, c.id, app);
        if (argv.length === 0 || forget.running)
            return;
        forget.command = argv;
        forget.running = true;
    }

    Component.onCompleted: {
        root.refresh();
        crypt.running = true;
        fw.running = true;
        var fpArgs = S.fingerprintArgs(Quickshell.env("USER") || Machine.loginUser);
        if (fpArgs.length > 0) {
            fp.command = fpArgs;
            fp.running = true;
        } else {
            root.facts = true;
        }
    }

    Privacy {
        id: privacy
    }

    Process {
        id: perms
        command: S.permissionsArgs()
        stdout: StdioCollector {
            id: permsOut
            onStreamFinished: root.permissions = S.parsePermissions(permsOut.text)
        }
    }
    Process {
        id: forget
        onExited: root.refresh()
    }
    Process {
        id: crypt
        command: S.encryptionArgs()
        stdout: StdioCollector {
            id: cryptOut
            onStreamFinished: root.encrypted = S.parseEncryption(cryptOut.text)
        }
    }
    Process {
        id: fw
        command: S.firewallArgs()
        stdout: StdioCollector {
            id: fwOut
            onStreamFinished: root.firewall = S.parseFirewall(fwOut.text)
        }
    }
    Process {
        id: fp
        stdout: StdioCollector {
            id: fpOut
            onStreamFinished: {
                root.fingerprint = S.parseFingerprints(fpOut.text);
                root.facts = true;
            }
        }
        // No fprintd: no sensor to speak of.
        onExited: (code, exitStatus) => root.facts = true
    }
    Timer {
        interval: 5000
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }

    component Value: Text {
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setFontSize
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    SettingsGroup {
        title: "Active Now"
        SettingsRow {
            first: true
            title: "Microphone"
            subtitleColor: privacy.mic ? Tokens.privacyMic : Tokens.textSecondary
            subtitle: S.inUse(privacy.apps.mic)
        }
        SettingsRow {
            title: "Camera"
            subtitleColor: privacy.camera ? Tokens.privacyCamera : Tokens.textSecondary
            subtitle: S.inUse(privacy.apps.camera)
        }
        SettingsRow {
            title: "Screen Recording"
            subtitleColor: privacy.screen ? Tokens.privacyScreen : Tokens.textSecondary
            subtitle: S.inUse(privacy.apps.screen)
        }
    }

    SettingsGroup {
        title: "Clipboard"
        SettingsRow {
            first: true
            title: "Clipboard history"
            subtitle: "Spotlight's “clip” search. Keeps everything copied, passwords included."
            locked: root.prefs !== null && root.prefs.isLocked("clipboard.history")
            MacSwitch {
                enabled: root.prefs !== null
                checked: root.prefs !== null && root.prefs.values["clipboard.history"] === true
                onToggled: root.prefs.set("clipboard.history", !checked)
            }
        }
    }

    SettingsGroup {
        title: "Security"
        SettingsRow {
            first: true
            title: "Disk encryption"
            Value {
                text: S.encryptionLabel(root.encrypted)
            }
        }
        SettingsRow {
            title: "Firewall"
            Value {
                text: S.firewallLabel(root.firewall)
            }
        }
        SettingsRow {
            title: "Lock screen"
            Value {
                text: S.lockLabel(root.prefs ? root.prefs.values["idle.lockAfter"] : 0)
            }
        }
        SettingsRow {
            title: "Fingerprint"
            Value {
                text: root.facts ? S.fingerprintLabel(root.fingerprint) : "…"
            }
        }
    }

    Repeater {
        model: root.withApps
        delegate: SettingsGroup {
            id: cat
            required property var modelData
            title: cat.modelData.label
            Repeater {
                model: cat.modelData.apps
                delegate: SettingsRow {
                    id: appRow
                    required property var modelData
                    required property int index
                    first: appRow.index === 0
                    title: appRow.modelData.app
                    subtitle: S.grantLabel(appRow.modelData.grant)
                    SettingsButton {
                        text: "Remove"
                        enabled: !forget.running
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: root.remove(cat.modelData, appRow.modelData.app)
                    }
                }
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: root.withApps.length === 0
            ? "No app has been given or refused the camera, microphone, location, screen capture or background activity through the desktop portal. Apps that run outside a sandbox open these devices directly and don't ask."
            : "Remove forgets an answer, so the portal asks the app again next time. Apps that run outside a sandbox open devices directly and don't appear here."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
