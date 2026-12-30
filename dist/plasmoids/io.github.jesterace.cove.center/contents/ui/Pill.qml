import QtQuick
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Small text button
Rectangle {
    id: pill
    property string text
    signal clicked
    implicitWidth: caption.implicitWidth + 24
    implicitHeight: 28
    radius: 14
    color: area.pressed ? Accent.veil(0.25) : area.containsMouse || activeFocus ? Accent.veil(0.2) : Accent.veil(0.12)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Txt { id: caption; anchors.centerIn: parent; width: Math.min(implicitWidth, pill.width - 16); elide: Text.ElideRight; text: pill.text; font.pixelSize: 13; weight: Font.Medium }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: pill.clicked() }
}
