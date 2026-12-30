import QtQuick
import QtQuick.Layouts
import "../../../io.github.jesterace.cove.dock/contents/accent"

ColumnLayout {
    id: month
    property date today: new Date()
    property int offset: 0 // months away from today's month
    readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property int startDay: Qt.locale().firstDayOfWeek % 7
    property var agenda: null
    property var picked: null // the day shown in the list, or null
    signal pick(date day)
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            text: Qt.locale().standaloneMonthName(month.first.getMonth()) + " " + month.first.getFullYear()
            font.pixelSize: 16
            weight: Font.Medium
            TapHandler { onTapped: month.offset = 0 }
        }
        RoundButton { implicitWidth: 30; implicitHeight: 30; icon: "chevron-left"; label: i18n("Previous month"); onClicked: month.offset-- }
        RoundButton { implicitWidth: 30; implicitHeight: 30; icon: "chevron-right"; label: i18n("Next month"); onClicked: month.offset++ }
    }

    Grid {
        columns: 7
        Repeater {
            model: 7
            Txt {
                required property int index
                width: 43
                height: 26
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().standaloneDayName((month.startDay + index) % 7, Locale.ShortFormat).slice(0, 2)
                font.pixelSize: 12
                color: Accent.faded
            }
        }
        Repeater {
            model: 42
            Item {
                id: cell
                required property int index
                readonly property date day: new Date(month.first.getFullYear(), month.first.getMonth(), 1 + index - (month.first.getDay() - month.startDay + 7) % 7)
                readonly property bool busy: month.agenda ? month.agenda.on(day).length > 0 : false
                readonly property bool isToday: day.toDateString() === month.today.toDateString()
                width: 43
                height: 37
                Rectangle {
                    anchors.centerIn: parent
                    width: 34
                    height: 34
                    radius: 17
                    color: cell.isToday ? Accent.color : over.hovered ? Accent.veil(0.12) : "transparent"
                    border.width: month.picked && !cell.isToday && month.picked.toDateString() === cell.day.toDateString() ? 2 : 0
                    border.color: Accent.color
                }
                HoverHandler { id: over }
                TapHandler { onTapped: month.pick(cell.day) }
                Txt {
                    anchors.centerIn: parent
                    text: cell.day.getDate()
                    weight: cell.isToday ? Font.DemiBold : Font.Normal
                    color: cell.isToday ? Accent.text : cell.day.getMonth() === month.first.getMonth() ? Accent.ink : Accent.veil(0.4)
                }
                Rectangle {
                    visible: cell.busy
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 28
                    width: 4
                    height: 4
                    radius: 2
                    color: cell.isToday ? Accent.text : Accent.color
                    opacity: cell.day.getMonth() === month.first.getMonth() ? 1 : 0.5
                }
            }
        }
    }
}
