pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "../bar"
import "../controlcentre"
import ".."
import "../lib/settings.js" as St
import "../lib/prefs.js" as P

// System Settings > Battery: charge level and status, battery health and
// cycle count, and Low Power Mode when power-profiles-daemon runs. The idle
// timers (dim, lock, display off) are Preferences keys, applied to hypridle by
// services/ServiceSettings.
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    readonly property var display: UPower.displayDevice
    // The laptop battery itself: health and its sysfs name live there.
    // qmllint disable missing-property
    readonly property var cell: {
        var ds = UPower.devices.values;
        for (var i = 0; i < ds.length; i++)
            if (ds[i].isLaptopBattery)
                return ds[i];
        return null;
    }
    // qmllint enable missing-property
    readonly property bool present: root.display !== null && root.display.ready && root.display.isPresent
    readonly property real fraction: !root.present ? 0 : (root.display.percentage > 1 ? root.display.percentage / 100 : root.display.percentage)
    readonly property string stateName: {
        if (!root.present)
            return "";
        switch (root.display.state) {
        case UPowerDeviceState.Charging:
            return "charging";
        case UPowerDeviceState.FullyCharged:
            return "full";
        case UPowerDeviceState.Discharging:
            return "discharging";
        default:
            return "pending";
        }
    }
    property string cycles: "—"
    property bool profilesAvailable: false

    spacing: Tokens.setSectionGap

    function start() {
        if (!root.active)
            return;
        if (root.cell && root.cell.nativePath !== "")
            cycleFile.path = "/sys/class/power_supply/" + root.cell.nativePath + "/cycle_count";
        profilesCheck.running = true;
    }
    onActiveChanged: start()
    onCellChanged: start()
    Component.onCompleted: start()

    FileView {
        id: cycleFile
        printErrors: false
        onLoaded: root.cycles = cycleFile.text().trim() || "—"
    }

    // Idle timers in seconds; 0 is never.
    readonly property var idleModel: [
        { value: "0", label: "Never" }, { value: "60", label: "1 minute" }, { value: "120", label: "2 minutes" },
        { value: "180", label: "3 minutes" }, { value: "300", label: "5 minutes" }, { value: "600", label: "10 minutes" },
        { value: "900", label: "15 minutes" }, { value: "1800", label: "30 minutes" }, { value: "3600", label: "1 hour" }
    ]

    function value(key) {
        return root.prefs ? root.prefs.values[key] : P.SCHEMA[key].default;
    }

    function locked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }

    // The chosen time, listed even when it isn't a preset (Nix can set any).
    function idleChoices(key) {
        var v = String(root.value(key));
        if (root.idleModel.some(m => m.value === v))
            return root.idleModel;
        var n = Number(v);
        var label = n % 60 === 0 ? (n / 60) + " minutes" : n % 60 === 30 ? Math.floor(n / 60) + "\u00bd minutes" : n + " seconds";
        return root.idleModel.concat([{ value: v, label: label }]).sort((a, b) => Number(a.value) - Number(b.value));
    }

    component IdleRow: SettingsRow {
        id: row
        property string key: ""
        locked: root.locked(row.key)
        SettingsPopUp {
            anchors.verticalCenter: parent.verticalCenter
            model: root.idleChoices(row.key)
            value: String(root.value(row.key))
            onPicked: v => root.prefs.set(row.key, Number(v))
        }
    }

    // power-profiles-daemon is optional; without it the PowerProfiles
    // singleton reports a default, so ask the bus whether it is there.
    Process {
        id: profilesCheck
        command: ["busctl", "--system", "--no-pager", "status", "net.hadess.PowerProfiles"]
        onExited: (code, status) => root.profilesAvailable = code === 0
    }

    SettingsGroup {
        SettingsRow {
            first: true
            height: Tokens.setRowHeight + 16
            title: root.present ? Math.round(root.fraction * 100) + "%" : "No battery"
            subtitle: root.present ? St.batteryStatus(root.stateName, UPower.onBattery, root.display.timeToEmpty, root.display.timeToFull) : ""
            leading: SettingsTile {
                glyph: root.stateName === "charging" || root.stateName === "full" ? "battery-charging" : "battery-full"
                tint: root.fraction < 0.2 && root.stateName === "discharging" ? Tokens.errorColor : "#30d158"
            }
            Rectangle {
                visible: root.present
                width: 200
                height: 8
                radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: Tokens.trackFill
                Rectangle {
                    width: parent.width * root.fraction
                    height: parent.height
                    radius: parent.radius
                    color: root.fraction < 0.2 && root.stateName === "discharging" ? Tokens.errorColor : Tokens.setConnectedDot
                }
            }
        }
    }

    SettingsGroup {
        visible: root.prefs !== null
        title: "Screen"
        IdleRow {
            first: true
            key: "idle.dimAfter"
            title: "Dim the display after"
        }
        IdleRow {
            key: "idle.lockAfter"
            title: "Lock the screen after"
        }
        IdleRow {
            key: "idle.displayOffAfter"
            title: "Turn the display off after"
        }
    }

    SettingsGroup {
        visible: root.present
        title: "Battery Health"
        SettingsRow {
            first: true
            title: "Condition"
            Text {
                text: root.cell && root.cell.healthSupported ? St.batteryHealth(root.cell.healthPercentage) : "—"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
            }
        }
        SettingsRow {
            title: "Maximum capacity"
            Text {
                text: root.cell && root.cell.healthSupported ? Math.round(root.cell.healthPercentage) + "%" : "—"
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
            }
        }
        SettingsRow {
            title: "Cycle count"
            Text {
                text: root.cycles
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
            }
        }
    }

    // Loaded only when the daemon is there: touching PowerProfiles without it
    // logs a warning.
    Loader {
        width: parent.width
        active: root.profilesAvailable
        sourceComponent: SettingsGroup {
            SettingsRow {
                first: true
                title: "Low Power Mode"
                subtitle: "Reduces energy use while on battery or power adapter"
                MacSwitch {
                    checked: PowerProfiles.profile === PowerProfile.PowerSaver
                    onToggled: PowerProfiles.profile = checked ? PowerProfile.Balanced : PowerProfile.PowerSaver
                }
            }
        }
    }
}
