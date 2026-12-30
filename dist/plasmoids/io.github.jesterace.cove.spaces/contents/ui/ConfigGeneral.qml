import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_look: look.currentIndex
    property alias cfg_dotSize: size.value
    property alias cfg_scroll: scroll.checked
    property alias cfg_wrap: wrap.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: look
            Kirigami.FormData.label: i18n("Show workspaces as:")
            model: [i18n("Dots"), i18n("Numbers"), i18n("Names")]
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Dot size:")
            enabled: look.currentIndex === 0
            QQC2.Slider {
                id: size
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                from: 4
                to: 16
                onMoved: value = Math.round(value)
                Accessible.name: i18n("Dot size")
            }
            QQC2.Label { text: i18n("%1 px", size.value) }
        }
        QQC2.CheckBox {
            id: scroll
            Kirigami.FormData.label: i18n("Mouse wheel:")
            text: i18n("Switch workspace by scrolling")
        }
        QQC2.CheckBox {
            id: wrap
            enabled: scroll.checked
            text: i18n("Go from the last one to the first, and back")
        }
    }
}
