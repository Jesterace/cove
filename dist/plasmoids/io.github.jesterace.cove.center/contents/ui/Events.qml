import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../../io.github.jesterace.cove.dock/contents/accent"

// The events of one day. For today it also lists what comes after.
Item {
    id: view
    required property var agenda
    required property date today
    required property date day
    signal handled
    signal setUp

    readonly property var rows: {
        const list = []
        const add = (date, always) => {
            const found = agenda.on(date)
            if (!found.length && !always) return
            list.push({ heading: title(date), empty: !found.length })
            for (const e of found) list.push({ event: e, date: date })
        }
        add(day, true)
        if (agenda.key(day) === agenda.key(today)) {
            for (let i = 1; i <= 30 && list.length < 14; ++i) add(new Date(today.getFullYear(), today.getMonth(), today.getDate() + i, 12), false)
        }
        return list
    }

    function title(date) {
        const tomorrow = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1, 12)
        if (agenda.key(date) === agenda.key(today)) return i18n("Today")
        if (agenda.key(date) === agenda.key(tomorrow)) return i18n("Tomorrow")
        return date.toLocaleDateString(Qt.locale(), "dddd d MMMM")
    }
    function clock(ms) { return new Date(ms).toLocaleTimeString(Qt.locale(), Locale.ShortFormat) }
    function when(event, date) {
        if (typeof event.start !== "number") return i18n("All day")
        const starts = agenda.key(new Date(event.start)) === agenda.key(date)
        const ends = agenda.key(new Date(Math.max(event.start, event.end - 1))) === agenda.key(date)
        if (starts && ends) return event.end > event.start ? clock(event.start) + " – " + clock(event.end) : clock(event.start)
        return starts ? i18n("From %1", clock(event.start)) : ends ? i18n("Until %1", clock(event.end)) : i18n("All day")
    }

    // Not connected yet
    Column {
        anchors.centerIn: parent
        width: parent.width - 40
        visible: !view.agenda.connected
        spacing: 14
        Ico { anchors.horizontalCenter: parent.horizontalCenter; name: "calendar"; width: 28; height: 28; opacity: 0.45 }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: i18n("See your Google Calendar here"); color: Accent.dim }
        Pill { anchors.horizontalCenter: parent.horizontalCenter; text: i18n("Connect"); onClicked: view.setUp() }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: view.agenda.connected
        spacing: 8

        Rectangle {
            visible: view.agenda.problem !== ""
            Layout.fillWidth: true
            implicitHeight: warning.implicitHeight + 20
            radius: 18
            color: Accent.veil(0.14)
            RowLayout {
                id: warning
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
                spacing: 12
                Ico { name: "circle-alert" }
                Txt {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: 13
                    text: view.agenda.problem === "link" ? i18n("A calendar link does not work. Paste it again in the settings.")
                        : view.agenda.problem === "network" ? i18n("Google Calendar can't be reached. This may be out of date.")
                        : i18n("The calendar settings could not be read.")
                }
            }
            TapHandler { enabled: view.agenda.problem !== "network"; onTapped: view.setUp() }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: view.rows
            boundsBehavior: Flickable.StopAtBounds
            Kirigami.WheelHandler { target: list }
            delegate: Loader {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                sourceComponent: modelData.event ? entry : heading

                Component {
                    id: heading
                    Column {
                        topPadding: row.index ? 8 : 0
                        bottomPadding: 2
                        leftPadding: 6
                        spacing: 6
                        Txt { text: row.modelData.heading; font.pixelSize: 13; weight: Font.Medium; color: Accent.dim }
                        Txt { visible: row.modelData.empty; text: view.agenda.loaded ? i18n("Nothing planned") : i18n("Loading…"); color: Accent.veil(0.6) }
                    }
                }
                Component {
                    id: entry
                    Rectangle {
                        id: card
                        readonly property var event: row.modelData.event
                        readonly property bool past: typeof event.end === "number" && event.end < view.agenda.now.getTime()
                        implicitHeight: texts.implicitHeight + 20
                        radius: 16
                        color: over.hovered ? Accent.veil(0.14) : Accent.veil(0.08)
                        opacity: past ? 0.55 : 1
                        HoverHandler { id: over }
                        TapHandler {
                            onTapped: {
                                Qt.openUrlExternally("https://calendar.google.com/calendar/r/day/" + Qt.formatDate(row.modelData.date, "yyyy/M/d"))
                                view.handled()
                            }
                        }
                        Rectangle { x: 12; y: 12; width: 3; height: parent.height - 24; radius: 1.5; color: Accent.color }
                        ColumnLayout {
                            id: texts
                            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 26; rightMargin: 12; topMargin: 10 }
                            spacing: 2
                            Txt { Layout.fillWidth: true; text: card.event.title || i18n("(No title)"); weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                            Txt {
                                Layout.fillWidth: true
                                font.pixelSize: 13
                                color: Accent.dim
                                elide: Text.ElideRight
                                text: [view.when(card.event, row.modelData.date), card.event.place,
                                    view.agenda.calendars.length > 1 ? view.agenda.calendars[card.event.calendar]?.name : ""].filter(x => x).join("  ·  ")
                            }
                        }
                    }
                }
            }
        }
    }
}
