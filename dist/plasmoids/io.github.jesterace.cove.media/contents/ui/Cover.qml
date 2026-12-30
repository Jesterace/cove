import QtQuick
import QtQuick.Effects
import "../../../io.github.jesterace.cove.dock/contents/accent"

// The album art with round corners, or a note when there is none.
Rectangle {
    id: cover
    property url art
    property color ink: Accent.ink
    property color veil: Accent.veil(0.12)
    color: veil
    Ico { anchors.centerIn: parent; name: "music"; color: cover.ink; implicitWidth: Math.max(18, cover.width / 4); implicitHeight: implicitWidth; visible: image.status !== Image.Ready }
    Image {
        id: image
        anchors.fill: parent
        source: cover.art
        sourceSize: Qt.size(cover.width * 2, cover.height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    }
    Rectangle { id: mask; anchors.fill: parent; radius: cover.radius; visible: false; layer.enabled: true }
}
