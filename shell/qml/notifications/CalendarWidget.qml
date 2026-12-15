pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../controlcentre"
import "../lib/calendar.js" as Cal
import "../lib/datetime.js" as D

// macOS's Calendar widget for Notification Centre: this month, today circled
// in red. Weeks start on the first day chosen in System Settings > Language
// & Region (preferences key region.firstWeekday), else the locale's.
GlassModule {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property date now: clock.date
    property var prefs: null
    readonly property int firstDay: D.firstDay(root.prefs ? root.prefs.values["region.firstWeekday"] : "auto", Qt.locale().firstDayOfWeek)
    readonly property var weeks: Cal.monthGrid(root.now.getFullYear(), root.now.getMonth(), root.firstDay, root.now)

    radius: Tokens.notifRadius
    color: Tokens.notifFill
    implicitHeight: column.implicitHeight + Tokens.calendarPadding * 2

    Column {
        id: column
        x: Tokens.calendarPadding
        y: Tokens.calendarPadding
        width: parent.width - Tokens.calendarPadding * 2
        spacing: 4

        Text {
            text: Qt.locale().standaloneMonthName(root.now.getMonth(), Locale.LongFormat).toUpperCase()
            color: Tokens.calendarAccent
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.calendarMonthFont
            font.weight: Font.Bold
        }

        Row {
            Repeater {
                model: Cal.weekdays(root.firstDay, d => Qt.locale().dayName(d, Locale.NarrowFormat))
                delegate: Text {
                    required property string modelData
                    width: column.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Tokens.textSecondary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.calendarWeekdayFont
                    font.weight: Font.DemiBold
                }
            }
        }

        Repeater {
            model: root.weeks
            delegate: Row {
                id: week
                required property var modelData
                Repeater {
                    model: week.modelData
                    delegate: Item {
                        id: cell
                        required property var modelData
                        width: column.width / 7
                        height: Tokens.calendarRowHeight
                        Rectangle {
                            visible: cell.modelData.today
                            anchors.centerIn: parent
                            width: Tokens.calendarTodaySize
                            height: width
                            radius: width / 2
                            color: Tokens.calendarAccent
                        }
                        Text {
                            anchors.centerIn: parent
                            text: cell.modelData.day > 0 ? cell.modelData.day : ""
                            color: Tokens.textPrimary
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.calendarDayFont
                            font.weight: cell.modelData.today ? Font.Bold : Font.Normal
                        }
                    }
                }
            }
        }
    }
}
