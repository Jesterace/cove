import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_barVolume: barVolume.checked
    property alias cfg_barBattery: barBattery.checked
    property alias cfg_barPercent: barPercent.checked
    property alias cfg_scrollStep: step.value
    property alias cfg_wifi: wifi.checked
    property alias cfg_bluetooth: bluetooth.checked
    property alias cfg_focusMode: focusMode.checked
    property alias cfg_nightLight: nightLight.checked
    property alias cfg_volume: volume.checked
    property alias cfg_brightness: brightness.checked
    property alias cfg_systemSettings: systemSettings.checked
    property alias cfg_lock: lock.checked
    property alias cfg_sleep: sleep.checked
    property alias cfg_power: power.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: barVolume; Kirigami.FormData.label: i18n("Show in the bar:"); text: i18n("Volume") }
        QQC2.CheckBox { id: barBattery; text: i18n("Battery, if there is one") }
        QQC2.CheckBox { id: barPercent; text: i18n("Battery percentage"); enabled: barBattery.checked }

        RowLayout {
            Kirigami.FormData.label: i18n("Scrolling changes volume by:")
            QQC2.Slider {
                id: step
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 0
                to: 10
                onMoved: value = Math.round(value)
                Accessible.name: i18n("Scrolling changes volume by")
            }
            QQC2.Label { text: step.value > 0 ? i18n("%1%", step.value) : i18n("Off") }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox { id: wifi; Kirigami.FormData.label: i18n("Switches in the menu:"); text: i18n("Wi-Fi") }
        QQC2.CheckBox { id: bluetooth; text: i18n("Bluetooth") }
        QQC2.CheckBox { id: focusMode; text: i18n("Focus") }
        QQC2.CheckBox { id: nightLight; text: i18n("Night light") }

        QQC2.CheckBox { id: volume; Kirigami.FormData.label: i18n("Sliders in the menu:"); text: i18n("Volume") }
        QQC2.CheckBox { id: brightness; text: i18n("Brightness, if the screen supports it") }

        QQC2.CheckBox { id: systemSettings; Kirigami.FormData.label: i18n("Buttons in the menu:"); text: i18n("System Settings") }
        QQC2.CheckBox { id: lock; text: i18n("Lock") }
        QQC2.CheckBox { id: sleep; text: i18n("Sleep") }
        QQC2.CheckBox { id: power; text: i18n("Shut down or restart") }
    }
}
