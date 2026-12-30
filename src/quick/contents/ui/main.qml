import QtQuick
import QtQuick.Layouts
import org.kde.bluezqt as BluezQt
import org.kde.kcmutils as KCM
import org.kde.notificationmanager as Notifications
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as Battery
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.private.volume as Volume
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Volume and battery in the bar; switches and sliders in the popup.
// Everything here is event driven, nothing polls.
PlasmoidItem {
    id: root

    readonly property var sink: Volume.PreferredDevice.sink
    readonly property int volume: sink ? Math.round(sink.volume / 655.36) : 0
    readonly property bool muted: sink ? sink.muted || volume === 0 : true
    readonly property var screen: screens.count > 0 ? screens.objectAt(0) : null
    readonly property bool focusMode: Notifications.Server.inhibited || until.getTime() > Date.now()
    property date until: notifications.notificationsInhibitedUntil ?? new Date(0)
    property bool nightEnabled: false

    preferredRepresentation: compactRepresentation
    toolTipMainText: battery.hasBatteries ? i18n("Volume %1%, battery %2%", volume, battery.percent) : i18n("Volume %1%", volume)
    toolTipSubText: ""

    function setVolume(percent) {
        if (!sink) return
        sink.volume = Math.round(Math.max(0, Math.min(100, percent)) * 655.36)
        if (percent > 0 && sink.muted) sink.muted = false
    }

    function toggleFocus() {
        const far = new Date()
        far.setFullYear(far.getFullYear() + 1)
        notifications.notificationsInhibitedUntil = focusMode ? new Date(0) : far
        if (focusMode) notifications.revokeApplicationInhibitions()
        notifications.save()
    }

    Backing { widget: root; before: 22 }
    Notifications.Settings { id: notifications; live: true }
    PlasmaNM.EnabledConnections { id: radio }
    PlasmaNM.NetworkStatus { id: network }
    PlasmaNM.AvailableDevices { id: devices }
    PlasmaNM.Handler { id: networkHandler }
    Battery.BatteryControlModel { id: battery }
    Sessions.SessionManagement { id: session }
    Brightness.ScreenBrightnessControl { id: brightness; isSilent: true }
    Instantiator {
        id: screens
        model: brightness.displays
        delegate: QtObject {
            required property string displayName
            required property int brightness
            required property int maxBrightness
        }
    }

    // Night light can only be paused from here; turning the feature on is a system setting.
    Plasma5Support.DataSource {
        id: night
        engine: "executable"
        readonly property string query: "sh -c 'for q in qdbus6 qdbus-qt6 qdbus; do command -v $q >/dev/null && exec $q org.kde.KWin /org/kde/KWin/NightLight org.kde.KWin.NightLight.enabled; done'"
        onNewData: (source, result) => {
            disconnectSource(source)
            root.nightEnabled = String(result["stdout"]).trim() === "true"
        }
    }
    onExpandedChanged: if (root.expanded) night.connectSource(night.query)

    compactRepresentation: MouseArea {
        Layout.minimumWidth: line.implicitWidth + 12
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        property bool wasExpanded: false
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onPressed: wasExpanded = root.expanded
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) { if (root.sink) root.sink.muted = !root.sink.muted }
            else root.expanded = !wasExpanded
        }
        onWheel: event => {
            const step = Plasmoid.configuration.scrollStep
            if (step > 0) root.setVolume(root.volume + (event.angleDelta.y > 0 ? step : -step))
        }
        Accessible.role: Accessible.Button
        Accessible.name: Plasmoid.title
        Accessible.onPressAction: root.expanded = !root.expanded

        Row {
            id: line
            anchors.centerIn: parent
            spacing: 10
            Ico { // stays, so that there is always something to click
                visible: !level.visible && !charge.visible
                name: "sliders-horizontal"; implicitWidth: 20; implicitHeight: 20; color: Accent.pillInk
            }
            Ico {
                id: level
                visible: Plasmoid.configuration.barVolume
                implicitWidth: 22; implicitHeight: 22; color: Accent.pillInk
                system: root.muted ? "audio-volume-muted-symbolic" : root.volume < 34 ? "audio-volume-low-symbolic" : root.volume < 67 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic"
            }
            Row {
                id: charge
                visible: battery.hasBatteries && Plasmoid.configuration.barBattery
                spacing: 5
                Ico {
                    implicitWidth: 22; implicitHeight: 22; color: Accent.pillInk
                    system: "battery-" + String(Math.round(battery.percent / 10) * 10).padStart(3, "0") + (battery.pluggedIn ? "-charging" : "") + "-symbolic"
                }
                Txt { visible: Plasmoid.configuration.barPercent; height: 22; text: battery.percent + "%"; color: Accent.pillInk }
            }
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 336
        Layout.preferredHeight: sheet.implicitHeight + 24
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        ColumnLayout {
            id: sheet
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            GridLayout {
                columns: 2
                columnSpacing: 10
                rowSpacing: 10
                Tile {
                    visible: Plasmoid.configuration.wifi
                    enabled: devices.wirelessDeviceAvailable
                    icon: on ? "wifi" : "wifi-off"
                    label: i18n("Wi-Fi")
                    detail: !enabled ? i18n("No adapter") : on ? "" : i18n("Off")
                    on: enabled && radio.wirelessEnabled
                    onClicked: networkHandler.enableWireless(!radio.wirelessEnabled)
                }
                Tile {
                    visible: Plasmoid.configuration.bluetooth
                    enabled: BluezQt.Manager.adapters.length > 0 || BluezQt.Manager.bluetoothBlocked
                    icon: "bluetooth"
                    label: i18n("Bluetooth")
                    detail: !enabled ? i18n("No adapter") : !on ? i18n("Off") : BluezQt.Manager.connectedDevices.length > 0 ? BluezQt.Manager.connectedDevices[0].name : ""
                    on: enabled && BluezQt.Manager.bluetoothOperational
                    onClicked: {
                        const enable = !BluezQt.Manager.bluetoothOperational
                        BluezQt.Manager.bluetoothBlocked = !enable
                        BluezQt.Manager.adapters.forEach(adapter => { adapter.powered = enable })
                    }
                }
                Tile {
                    visible: Plasmoid.configuration.focusMode
                    icon: on ? "bell-off" : "bell"
                    label: i18n("Focus")
                    detail: on ? i18n("Notifications off") : ""
                    on: root.focusMode
                    onClicked: root.toggleFocus()
                }
                Tile {
                    visible: Plasmoid.configuration.nightLight
                    icon: "moon"
                    label: i18n("Night light")
                    detail: !root.nightEnabled ? i18n("Set up") : on ? "" : i18n("Paused")
                    on: root.nightEnabled && !Brightness.NightLightInhibitor.inhibited
                    onClicked: {
                        if (root.nightEnabled) Brightness.NightLightInhibitor.toggleInhibition()
                        else { KCM.KCMLauncher.openSystemSettings("kcm_nightlight"); root.expanded = false }
                    }
                }
            }

            Level {
                Layout.leftMargin: 6
                Layout.topMargin: 4
                visible: Plasmoid.configuration.volume && root.sink !== null && root.sink !== undefined
                icon: root.muted ? "volume-x" : "volume-2"
                label: i18n("Volume")
                value: Math.min(100, root.volume)
                dim: root.muted
                onMoved: v => root.setVolume(v)
                onIconClicked: root.sink.muted = !root.sink.muted
            }
            Level {
                Layout.leftMargin: 6
                visible: Plasmoid.configuration.brightness && brightness.isBrightnessAvailable && root.screen !== null
                icon: "sun"
                label: i18n("Brightness")
                from: 5
                value: root.screen ? Math.round(100 * root.screen.brightness / Math.max(1, root.screen.maxBrightness)) : 0
                onMoved: v => brightness.setBrightness(root.screen.displayName, Math.round(v * root.screen.maxBrightness / 100))
            }

            RowLayout {
                Layout.topMargin: 2
                Layout.leftMargin: 6
                spacing: 10
                Ico { visible: battery.hasBatteries; name: battery.pluggedIn ? "battery-charging" : "battery"; implicitWidth: 20; implicitHeight: 20 }
                Txt {
                    Layout.fillWidth: true
                    text: !battery.hasBatteries ? "" : battery.pluggedIn ? i18n("%1%, plugged in", battery.percent) : i18n("%1%", battery.percent)
                    font.pixelSize: 13
                    color: Accent.dim
                }
                RoundButton { visible: Plasmoid.configuration.systemSettings; icon: "sliders-horizontal"; label: i18n("System Settings"); onClicked: { KCM.KCMLauncher.openSystemSettings(""); root.expanded = false } }
                RoundButton { visible: Plasmoid.configuration.lock; icon: "lock"; label: i18n("Lock"); onClicked: { root.expanded = false; session.lock() } }
                RoundButton { visible: Plasmoid.configuration.sleep; icon: "moon-star"; label: i18n("Sleep"); enabled: session.canSuspend; onClicked: { root.expanded = false; session.suspend() } }
                RoundButton { visible: Plasmoid.configuration.power; icon: "power"; label: i18n("Shut down or restart"); onClicked: { root.expanded = false; session.requestLogoutPrompt() } }
            }
        }
    }
}
