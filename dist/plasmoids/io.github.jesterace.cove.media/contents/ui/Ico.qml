import QtQuick
import org.kde.kirigami as Kirigami
import "../../../io.github.jesterace.cove.dock/contents/accent"

// One of the widget's own line icons, or a system icon when `system` is set.
Kirigami.Icon {
    property string name
    property string system
    implicitWidth: 18
    implicitHeight: 18
    source: system || Qt.resolvedUrl("../icons/cove-" + name + ".svg")
    isMask: true
    color: Accent.ink
}
