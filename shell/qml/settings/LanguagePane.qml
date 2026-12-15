pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../lib/datetime.js" as D

// System Settings > Language & Region: the system language, shown (NixOS
// sets it: i18n.defaultLocale, not something a user session can change),
// and the first day of the week for Notification Centre's calendar
// (preferences key region.firstWeekday).
Column {
    id: root

    property bool active: false
    property var sheetHost: null
    property var prefs: null

    // "en_US" from localectl, "" until read or when none is set.
    property string locale: ""
    property bool loaded: false

    readonly property string language: {
        if (!root.loaded)
            return "";
        if (root.locale === "")
            return "Not set";
        var l = Qt.locale(root.locale);
        var lang = l.nativeLanguageName;
        var terr = l.nativeTerritoryName;
        return lang === "" ? root.locale : terr === "" ? lang : lang + " (" + terr + ")";
    }

    spacing: Tokens.setSectionGap

    function isLocked(key) {
        return root.prefs !== null && root.prefs.isLocked(key);
    }
    function value(key) {
        return root.prefs ? root.prefs.values[key] : "auto";
    }

    Component.onCompleted: read.running = true

    Process {
        id: read
        command: D.localeArgs()
        stdout: StdioCollector {
            id: readOut
            onStreamFinished: {
                root.locale = D.parseLocale(readOut.text);
                root.loaded = true;
            }
        }
    }

    SettingsGroup {
        title: "Language"
        SettingsRow {
            first: true
            title: "System language"
            Text {
                text: root.language
                color: Tokens.textSecondary
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.setFontSize
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    SettingsGroup {
        title: "Calendar"
        SettingsRow {
            first: true
            title: "First day of the week"
            locked: root.isLocked("region.firstWeekday")
            SettingsPopUp {
                anchors.verticalCenter: parent.verticalCenter
                enabled: root.prefs !== null
                model: D.WEEK_STARTS.map(w => ({ value: w.id, label: w.label }))
                value: root.value("region.firstWeekday")
                onPicked: v => root.prefs.set("region.firstWeekday", v)
            }
        }
    }

    Text {
        width: parent.width
        wrapMode: Text.Wrap
        leftPadding: 4
        text: "The language and region formats come from your system configuration (i18n.defaultLocale in NixOS). Automatic follows the first day of the week of that locale."
        color: Tokens.textSecondary
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.setCaptionSize
    }
}
