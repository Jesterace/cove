import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.private.volume as Volume

// Apps that are recording from a microphone or have a camera open.
Item {
    id: use
    property var mic: []
    property var camera: []
    readonly property var source: Volume.PreferredDevice.source

    function update() {
        const real = []
        for (let i = 0; i < sources.count; ++i) real.push(sources.objectAt(i)?.number)
        const names = []
        for (let i = 0; i < streams.count; ++i) {
            const s = streams.objectAt(i)
            // Recording what the speakers play is not the microphone.
            if (s && !s.hidden && real.includes(s.device) && !names.includes(s.name)) names.push(s.name)
        }
        mic = names
    }

    Instantiator {
        id: sources
        model: Volume.SourceModel {}
        delegate: QtObject {
            required property var model
            readonly property int number: model.Index
        }
        onObjectAdded: Qt.callLater(use.update)
        onObjectRemoved: Qt.callLater(use.update)
    }
    Instantiator {
        id: streams
        model: Volume.SourceOutputModel {}
        delegate: QtObject {
            required property var model
            readonly property bool hidden: model.VirtualStream ?? false
            readonly property int device: model.PulseObject?.deviceIndex ?? -1
            readonly property string name: model.PulseObject?.client?.name || model.Name || i18n("An app")
            onHiddenChanged: Qt.callLater(use.update)
            onDeviceChanged: Qt.callLater(use.update)
            onNameChanged: Qt.callLater(use.update)
        }
        onObjectAdded: Qt.callLater(use.update)
        onObjectRemoved: Qt.callLater(use.update)
    }

    // camera.py answers when something changes, then is started again.
    function watch() {
        const script = decodeURIComponent(Qt.resolvedUrl("../scripts/camera.py").toString().replace(/^file:\/\//, ""))
        const quote = s => "'" + s.replace(/'/g, "'\\''") + "'"
        const last = "[" + camera.map(n => JSON.stringify(n)).join(", ") + "]"
        runner.connectSource("exec python3 " + quote(script) + " " + quote(last))
    }
    Component.onCompleted: watch()
    Timer { id: retry; interval: 300000; onTriggered: use.watch() }
    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (command, result) => {
            disconnectSource(command)
            try {
                use.camera = JSON.parse(result["stdout"])
                use.watch()
            } catch (e) {
                console.warn("Cove: camera check stopped", result["stderr"])
                retry.start()
            }
        }
    }
}
