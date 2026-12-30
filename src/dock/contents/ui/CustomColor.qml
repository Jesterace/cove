import QtQuick
import org.kde.kquickcontrols as KQuickControls

// Any other color, with KDE's color picker.
KQuickControls.ColorButton {
    property color value
    signal picked(color choice)
    showAlphaChannel: false
    onValueChanged: color = value
    onAccepted: choice => picked(choice)
}
