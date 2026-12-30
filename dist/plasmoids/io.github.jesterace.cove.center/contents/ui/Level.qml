import QtQuick
import QtQuick.Layouts
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Icon, slider bar and percentage. `moved` gives the new value from 0 to 100.
RowLayout {
    id: level
    property string icon
    property string label
    property int value: 0
    property bool dim: false
    property int from: 0
    signal moved(int value)
    signal iconClicked
    spacing: 12

    Ico {
        name: level.icon
        implicitWidth: 20
        implicitHeight: 20
        TapHandler { onTapped: level.iconClicked() }
    }
    MouseArea {
        id: track
        Layout.fillWidth: true
        implicitHeight: 28
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: level.label
        readonly property real shown: pressed ? drag_ : level.value
        property real drag_: 0
        function set(v) {
            drag_ = Math.max(level.from, Math.min(100, Math.round(v)))
            level.moved(drag_)
        }
        onPressed: mouse => set(100 * mouse.x / width)
        onPositionChanged: mouse => { if (pressed) set(100 * mouse.x / width) }
        onWheel: event => set(level.value + (event.angleDelta.y > 0 ? 5 : -5))
        Keys.onLeftPressed: set(level.value - 5)
        Keys.onRightPressed: set(level.value + 5)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: track.containsPress || track.activeFocus ? 14 : 12
            radius: height / 2
            color: Accent.veil(0.15)
            Rectangle {
                width: Math.max(height, parent.width * track.shown / 100)
                height: parent.height
                radius: height / 2
                color: level.dim ? Accent.veil(0.45) : Accent.ink
            }
        }
    }
    Txt {
        Layout.preferredWidth: 26
        horizontalAlignment: Text.AlignRight
        text: Math.round(track.shown)
        font.pixelSize: 13
        color: Accent.dim
    }
}
