import QtQuick
import QtQuick.Layouts
import "../../../io.github.jesterace.cove.dock/contents/accent"

// The next 12 hours and the next 5 days, side by side.
Rectangle {
    id: forecast
    property var info: null
    readonly property bool twelve: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    implicitHeight: 92
    radius: 20
    color: Accent.veil(0.08)

    function hour(text) {
        const h = Number(String(text).slice(0, 2))
        return twelve ? (h % 12 || 12) + (h < 12 ? " am" : " pm") : text
    }

    component Slot: Column {
        property string heading
        property string icon
        property string value
        property string faint
        spacing: 5
        Layout.fillWidth: true
        Layout.preferredWidth: 10
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: heading; font.pixelSize: 12; color: Accent.dim }
        Ico { anchors.horizontalCenter: parent.horizontalCenter; name: "weather-" + icon; width: 20; height: 20 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            Txt { text: value; font.pixelSize: 13; weight: Font.Medium }
            Txt { visible: text; text: faint; font.pixelSize: 13; color: Accent.veil(0.6) }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 0
        Repeater {
            model: forecast.info?.hourly ?? []
            Slot {
                required property var modelData
                heading: forecast.hour(modelData.time)
                icon: modelData.icon
                value: modelData.temp + "°"
            }
        }
        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 56; Layout.leftMargin: 4; Layout.rightMargin: 4; color: Accent.veil(0.15) }
        Repeater {
            model: forecast.info?.daily ?? []
            Slot {
                required property var modelData
                Layout.preferredWidth: 12
                heading: new Date(modelData.date + "T12:00").toLocaleDateString(Qt.locale(), "ddd").replace(".", "")
                icon: modelData.icon
                value: modelData.max + "°"
                faint: modelData.min + "°"
            }
        }
    }
}
