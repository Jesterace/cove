import QtQuick
import QtQuick.Layouts
import "../../../io.github.jesterace.cove.dock/contents/accent"

// A button with an icon and a few words
Rectangle {
    id: action
    property string icon
    property string label
    signal clicked
    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 28
    implicitHeight: 36
    radius: 18
    color: mouse.pressed ? Accent.veil(0.25) : mouse.containsMouse || activeFocus ? Accent.veil(0.2) : Accent.veil(0.12)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Row {
        id: line
        anchors.centerIn: parent
        spacing: 8
        Ico { visible: action.icon !== ""; anchors.verticalCenter: parent.verticalCenter; name: action.icon; implicitWidth: 16; implicitHeight: 16 }
        Txt { anchors.verticalCenter: parent.verticalCenter; text: action.label; font.pixelSize: 13; weight: Font.Medium }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: action.clicked() }
}
