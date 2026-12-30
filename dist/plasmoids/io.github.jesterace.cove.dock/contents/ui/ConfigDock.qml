import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page
    property alias cfg_iconSize: icon.value
    property alias cfg_hoverSize: hover.value
    property alias cfg_bounceHeight: bounce.value
    property alias cfg_bounceCount: count.value

    property color cfg_accentColor

    // Filled in by Plasma
    property color cfg_accentColorDefault
    property int cfg_iconSizeDefault
    property int cfg_hoverSizeDefault
    property int cfg_bounceHeightDefault
    property int cfg_bounceCountDefault

    component Size: RowLayout {
        property alias value: slider.value
        property alias from: slider.from
        property alias to: slider.to
        property int step: 2
        property bool plain: false // a number of times instead of pixels
        property string off // shown instead of the number at the lowest value
        QQC2.Slider {
            id: slider
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            onMoved: value = parent.step * Math.round(value / parent.step) // a real step would draw a comb of tick marks
            Accessible.name: parent.Kirigami.FormData.label
        }
        QQC2.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 7
            text: parent.off && slider.value <= slider.from ? parent.off : parent.plain ? slider.value : i18n("%1 px", slider.value)
        }
    }

    Kirigami.FormLayout {
        RowLayout {
            Kirigami.FormData.label: i18n("Accent color:")
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [
                    { name: i18n("Blue"), color: "#3D8BFD" }, { name: i18n("Violet"), color: "#8B5CF6" }, { name: i18n("Pink"), color: "#EC2F8C" },
                    { name: i18n("Red"), color: "#EF3E3E" }, { name: i18n("Orange"), color: "#F97316" }, { name: i18n("Green"), color: "#16B364" },
                    { name: i18n("Teal"), color: "#0FB5AE" }
                ]
                QQC2.AbstractButton {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: Qt.colorEqual(page.cfg_accentColor, modelData.color)
                    implicitWidth: 26
                    implicitHeight: 26
                    Accessible.name: modelData.name
                    QQC2.ToolTip.text: modelData.name
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 600
                    onClicked: page.cfg_accentColor = modelData.color
                    contentItem: Rectangle {
                        radius: 13
                        color: "transparent"
                        border.width: swatch.chosen || swatch.hovered || swatch.visualFocus ? 2 : 0
                        border.color: swatch.modelData.color
                        Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: swatch.modelData.color }
                    }
                }
            }
            Loader { // in a file of its own, so the page still opens without KDE's color picker
                source: "CustomColor.qml"
                onLoaded: {
                    item.value = Qt.binding(() => page.cfg_accentColor)
                    item.picked.connect(choice => page.cfg_accentColor = choice)
                }
            }
        }
        Size { id: icon; Kirigami.FormData.label: i18n("Icon size:"); from: 36; to: 80 }
        Size { id: hover; Kirigami.FormData.label: i18n("Icon size on hover:"); from: 36; to: 128 }
        Size { id: bounce; Kirigami.FormData.label: i18n("Bounce height:"); from: 0; to: 80; off: i18n("Off") }
        Size { id: count; Kirigami.FormData.label: i18n("Number of bounces:"); from: 0; to: 10; step: 1; plain: true; off: i18n("Until app opens"); enabled: bounce.value > 0 }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            text: hover.value <= icon.value ? i18n("Icons don't grow, because the size on hover is not bigger than the icon size.")
                : i18n("The accent color is for the dock and the islands. The bar changes its height with the icon size.")
        }
    }
}
