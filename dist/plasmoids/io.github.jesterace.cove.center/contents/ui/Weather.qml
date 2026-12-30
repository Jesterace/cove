import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// Current weather from weather.py, refreshed every 20 minutes.
Item {
    id: weather
    property string city
    property var data: null
    readonly property bool ready: data !== null && data.ok === true && data.temp !== null
    readonly property bool needsCity: data !== null && data.needs_city === true

    function refresh() {
        const script = Qt.resolvedUrl("../scripts/weather.py").toString().replace(/^file:\/\//, "")
        const quote = s => "'" + s.replace(/'/g, "'\\''") + "'"
        runner.connectSource("python3 " + quote(decodeURIComponent(script)) + (city ? " --city " + quote(city) : ""))
    }

    onCityChanged: refresh()
    Component.onCompleted: refresh()

    Timer { interval: 1200000; running: true; repeat: true; onTriggered: weather.refresh() }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            try {
                weather.data = JSON.parse(result["stdout"])
            } catch (e) {
                console.warn("Cove weather: no usable answer", result["stderr"])
            }
        }
    }
}
