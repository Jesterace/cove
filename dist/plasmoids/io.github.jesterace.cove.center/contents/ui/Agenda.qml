import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// Calendar events from agenda.py, refreshed every 15 minutes. View only.
Item {
    id: agenda
    property string links // private: never log this or put it in a command
    property date now
    property var calendars: []
    property var events: []
    property var days: ({}) // "2026-12-26": [events]
    property string problem // "" or "settings", "link", "network"
    property bool loaded: false
    readonly property bool connected: links.trim() !== ""
    property string mark
    property double lastTry: 0

    // The next event with a time: up to an hour ahead, and for five minutes after it starts.
    readonly property var next: {
        const t = now.getTime()
        return events.find(e => typeof e.start === "number" && e.start > t - 300000 && e.start <= t + 3600000) ?? null
    }
    readonly property int minutes: next ? Math.max(0, Math.ceil((next.start - now.getTime()) / 60000)) : 0

    function key(date) { return Qt.formatDate(date, "yyyy-MM-dd") }
    function on(date) { return days[key(date)] ?? [] }

    function refresh() {
        if (!connected || runner.connectedSources.length > 0) return
        lastTry = Date.now()
        const script = decodeURIComponent(Qt.resolvedUrl("../scripts/agenda.py").toString().replace(/^file:\/\//, ""))
        runner.connectSource("python3 '" + script.replace(/'/g, "'\\''") + "' " + Qt.md5(links) + " " + mark)
    }
    // For when the island is opened: new events should not take a quarter of an hour to show.
    function freshen() { if (Date.now() - lastTry > 120000) refresh() }

    function take(answer) {
        const map = {}
        for (const e of answer.events) {
            const timed = typeof e.start === "number"
            const from = timed ? new Date(e.start) : new Date(e.start + "T12:00")
            const last = timed ? new Date(Math.max(e.start, e.end - 1)) : new Date(new Date(e.end + "T12:00").getTime() - 86400000)
            const stop = key(last)
            const day = new Date(from.getFullYear(), from.getMonth(), from.getDate(), 12)
            for (let i = 0; i < 500 && key(day) <= stop; ++i) {
                const name = key(day)
                if (!map[name]) map[name] = []
                map[name].push(e)
                day.setDate(day.getDate() + 1)
            }
        }
        calendars = answer.calendars
        events = answer.events
        days = map
        problem = answer.problem || (answer.calendars.find(c => c.problem)?.problem ?? "")
        loaded = true
    }

    function restart() {
        for (const source of runner.connectedSources) runner.disconnectSource(source)
        mark = ""
        loaded = false
        take({ calendars: [], events: [], problem: "" })
        loaded = false
        refresh()
    }
    onLinksChanged: restart()
    Component.onCompleted: refresh()

    Timer { interval: agenda.problem === "network" ? 120000 : 900000; running: agenda.connected; repeat: true; onTriggered: agenda.refresh() }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            const text = String(result["stdout"]).trim()
            if (text === "same") return
            try {
                const cut = text.indexOf("\n")
                agenda.take(JSON.parse(text.slice(cut + 1)))
                agenda.mark = cut > 0 ? text.slice(0, cut) : ""
            } catch (e) {
                console.warn("Cove calendar: no usable answer")
                agenda.problem = "network"
                agenda.loaded = true
            }
        }
    }
}
