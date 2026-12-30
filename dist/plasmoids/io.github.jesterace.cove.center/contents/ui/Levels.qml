import QtQuick
import org.kde.bluezqt as BluezQt
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.plasma.private.volume as Volume

// Says when a volume, brightness or switch changes, whoever changed it.
Item {
    id: levels
    signal level(string icon, int percent)
    signal note(string icon, string text)

    property bool ready: false
    Timer { id: settle; interval: 3000; running: true; onTriggered: levels.ready = true }
    function pause() { ready = false; settle.interval = 1500; settle.restart() }

    readonly property var sink: Volume.PreferredDevice.sink
    readonly property var source: Volume.PreferredDevice.source
    onSinkChanged: pause()
    onSourceChanged: pause()

    readonly property int volume: sink ? Math.round(sink.volume / 655.36) : -1
    readonly property bool muted: sink?.muted ?? false
    readonly property bool micMuted: source?.muted ?? false
    function showVolume() {
        if (!ready || !sink) return
        if (muted || volume === 0) note("volume-x", i18n("Muted"))
        else level(volume < 50 ? "volume-1" : "volume-2", volume)
    }
    onVolumeChanged: showVolume()
    onMutedChanged: showVolume()
    onMicMutedChanged: if (ready) note(micMuted ? "mic-off" : "mic", micMuted ? i18n("Microphone muted") : i18n("Microphone on"))

    Brightness.ScreenBrightnessControl { id: screenControl; isSilent: true }
    Instantiator {
        model: screenControl.displays
        delegate: QtObject {
            required property int brightness
            required property int maxBrightness
            readonly property int percent: maxBrightness > 0 ? Math.round(100 * brightness / maxBrightness) : 0
            onPercentChanged: if (levels.ready) levels.level("sun", percent)
        }
        onObjectAdded: levels.pause()
    }
    Brightness.KeyboardBrightnessControl {
        id: keys
        isSilent: true
        readonly property int percent: brightnessMax > 0 ? Math.round(100 * brightness / brightnessMax) : 0
        onPercentChanged: if (levels.ready) levels.level("keyboard", percent)
    }

    PlasmaNM.EnabledConnections { id: radio }
    readonly property bool wifi: radio.wirelessEnabled
    onWifiChanged: if (ready) note(wifi ? "wifi" : "wifi-off", wifi ? i18n("Wi-Fi on") : i18n("Wi-Fi off"))
    readonly property bool bluetooth: BluezQt.Manager.bluetoothOperational
    onBluetoothChanged: if (ready) note("bluetooth", bluetooth ? i18n("Bluetooth on") : i18n("Bluetooth off"))
}
