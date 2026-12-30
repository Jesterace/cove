import QtQuick
import QtQuick.Layouts
import "../../../io.github.jesterace.cove.dock/contents/accent"

Rectangle {
    id: tile
    property string icon
    property string label
    property string detail
    property bool on: false
    signal clicked
    Layout.fillWidth: true
    Layout.preferredWidth: 10
    Layout.preferredHeight: 52
    radius: 26
    opacity: enabled ? 1 : 0.4
    color: on ? (mouse.containsMouse || activeFocus ? Accent.hover : Accent.color) : (mouse.containsMouse || activeFocus ? Accent.veil(0.2) : Accent.veil(0.12))
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: on
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 14
        spacing: 11
        Ico { name: tile.icon; implicitWidth: 20; implicitHeight: 20; color: tile.on ? Accent.text : Accent.ink }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt { Layout.fillWidth: true; text: tile.label; color: tile.on ? Accent.text : Accent.ink; weight: Font.Medium; elide: Text.ElideRight }
            Txt { Layout.fillWidth: true; visible: text; text: tile.detail; font.pixelSize: 12; color: tile.on ? Accent.text : Accent.dim; elide: Text.ElideRight }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: tile.clicked()
    }
}
