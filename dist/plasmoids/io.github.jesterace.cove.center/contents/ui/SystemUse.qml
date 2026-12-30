import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// CPU, memory and disk use in percent (-1 while unknown). Reads only while `active`.
Item {
    id: use
    property bool active: false
    property real cpu: -1
    property real memory: -1
    property real disk: -1
    property var last: null

    readonly property string command: "sh -c 'head -n 1 /proc/stat; grep -E \"^(MemTotal|MemAvailable):\" /proc/meminfo; LC_ALL=C df -kP / | tail -n 1'"

    function parse(output) {
        let total = 0
        for (const line of output.split("\n")) {
            const f = line.trim().split(/\s+/)
            if (f[0] === "cpu") {
                const v = f.slice(1, 9).map(Number) // user nice system idle iowait irq softirq steal
                const now = { all: v.reduce((a, b) => a + b, 0), idle: v[3] + v[4] }
                if (last && now.all > last.all) cpu = 100 * (1 - (now.idle - last.idle) / (now.all - last.all))
                last = now
            } else if (f[0] === "MemTotal:") {
                total = Number(f[1])
            } else if (f[0] === "MemAvailable:" && total > 0) {
                memory = 100 * (1 - Number(f[1]) / total)
            } else if (f.length >= 6 && f[5] === "/") {
                disk = 100 * Number(f[2]) / (Number(f[2]) + Number(f[3]))
            }
        }
    }

    onActiveChanged: {
        if (!active) return
        last = null
        cpu = -1
        reader.connectSource(command)
        second.restart()
    }

    // CPU use needs two readings, so take the second one early.
    Timer { id: second; interval: 500; onTriggered: reader.connectSource(use.command) }
    Timer { interval: 2000; running: use.active; repeat: true; onTriggered: reader.connectSource(use.command) }

    Plasma5Support.DataSource {
        id: reader
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            use.parse(String(result["stdout"] || ""))
        }
    }
}
