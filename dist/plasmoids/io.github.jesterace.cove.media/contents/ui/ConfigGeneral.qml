import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_showCover: showCover.checked
    property alias cfg_showArtist: showArtist.checked
    property alias cfg_showProgress: showProgress.checked
    property alias cfg_showSkip: showSkip.checked
    property alias cfg_titleWidth: titleWidth.value
    property alias cfg_scrollStep: step.value
    property alias cfg_hideIdle: hideIdle.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showCover; Kirigami.FormData.label: i18n("Show in the island:"); text: i18n("Cover") }
        QQC2.CheckBox { id: showArtist; text: i18n("Artist") }
        QQC2.CheckBox { id: showProgress; text: i18n("Progress line") }
        QQC2.CheckBox { id: showSkip; text: i18n("Previous and next buttons") }

        RowLayout {
            Kirigami.FormData.label: i18n("Longest title:")
            QQC2.Slider {
                id: titleWidth
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 80
                to: 400
                onMoved: value = Math.round(value / 10) * 10
                Accessible.name: i18n("Longest title")
            }
            QQC2.Label { text: i18n("%1 pixels", titleWidth.value) }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Scrolling changes the player's volume by:")
            QQC2.Slider {
                id: step
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 0
                to: 10
                onMoved: value = Math.round(value)
                Accessible.name: i18n("Scrolling changes the player's volume by")
            }
            QQC2.Label { text: step.value > 0 ? i18n("%1%", step.value) : i18n("Off") }
        }

        QQC2.CheckBox { id: hideIdle; Kirigami.FormData.label: i18n("Without a player:"); text: i18n("Hide the island") }
    }
}
