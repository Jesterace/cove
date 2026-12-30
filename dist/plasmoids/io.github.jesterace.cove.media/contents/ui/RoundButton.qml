import QtQuick
import "../../../io.github.jesterace.cove.dock/contents/accent"

Rectangle {
    id: button
    property alias icon: glyph.name
    property string label
    property alias iconSize: glyph.implicitWidth
    signal clicked
    implicitWidth: 36
    implicitHeight: 36
    radius: height / 2
    color: mouse.pressed ? Accent.veil(0.25) : mouse.containsMouse || activeFocus ? Accent.veil(0.18) : Accent.veil(0.1)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Ico { id: glyph; implicitHeight: implicitWidth; anchors.centerIn: parent; opacity: button.enabled ? 1 : 0.35 }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
