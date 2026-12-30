import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.plasmoid
import "../../../io.github.jesterace.cove.dock/contents/accent"

PlasmoidItem {
    id: root

    readonly property date now: clock.dateTime
    // The clock in the bar leaves out AM and PM.
    readonly property string time: now.toLocaleTimeString(Qt.locale(), Qt.locale().timeFormat(Locale.ShortFormat).replace(/\s*(ap?|t+)\b/gi, "").trim())
        .replace(/\s*[ap]\.?m\.?/i, "")

    preferredRepresentation: compactRepresentation
    toolTipMainText: ""
    toolTipSubText: ""

    PlasmaClock.Clock { id: clock }
    Weather { id: weather; city: Plasmoid.configuration.city }
    Agenda { id: planner; links: Plasmoid.configuration.calendars; now: root.now }
    Player { id: player }
    Alerts { id: notices; hold: root.expanded || root.hovered }
    InUse { id: sensors }
    Levels { id: levels }
    SystemUse { id: system; active: root.expanded }

    // A short message in the pill: volume, brightness, a switch, or a finished copy.
    property var flash: null // { icon, percent or text, system icon }
    property bool hovered: false
    function show(what, time) {
        flash = what
        flashEnd.interval = time
        flashEnd.restart()
    }
    Timer { id: flashEnd; onTriggered: root.flash = null }
    Connections {
        target: levels
        function onLevel(icon, percent) { root.show({ icon: icon, percent: percent }, 1600) }
        function onNote(icon, text) { root.show({ icon: icon, text: text }, 1800) }
    }
    Connections {
        target: notices
        function onJobFinished(summary, failed) {
            root.show({ icon: failed ? "circle-alert" : "circle-check", text: failed ? i18n("%1 failed", summary) : i18n("%1 finished", summary) }, 4000)
        }
    }
    onExpandedChanged: if (root.expanded) {
        notices.markRead()
        planner.freshen()
    }

    compactRepresentation: MouseArea {
        id: bar
        readonly property var alert: notices.current
        readonly property string mode: root.flash ? "flash" : alert && !root.expanded ? "alert" : "line"
        // Keep the pill's normal width for sliders, so it does not jump.
        readonly property real contentWidth: mode === "alert" ? Math.max(line.implicitWidth, message.implicitWidth)
            : mode === "flash" ? Math.max(line.implicitWidth, flashText.visible ? flashRow.implicitWidth : 0) : line.implicitWidth
        Layout.minimumWidth: contentWidth + 24
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onContainsMouseChanged: root.hovered = containsMouse
        Accessible.role: Accessible.Button
        Accessible.name: mode === "alert" ? alert.summary : root.time
        Accessible.onPressAction: root.expanded = !root.expanded
        property bool wasExpanded: false
        onPressed: wasExpanded = root.expanded
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) alert?.expire()
            else root.expanded = !wasExpanded
        }

        // The clock label of a Blackbox style
        KSvg.FrameSvgItem {
            visible: Accent.clockLabel
            imagePath: Accent.clockLabel ? "widgets/cove-pill" : ""
            prefix: "clock"
            anchors.centerIn: parent
            width: parent.width + 26
            height: 28
        }

        component Fade: Row {
            property bool on
            anchors.centerIn: parent
            height: parent.height
            opacity: on ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        // Time, date, weather and what is going on
        Fade {
            id: line
            on: bar.mode === "line"
            spacing: 12
            Txt { height: parent.height; text: root.time; font.pixelSize: 16; weight: Font.DemiBold; color: Accent.pillInk }
            Txt {
                visible: Plasmoid.configuration.showDate
                height: parent.height
                text: root.now.toLocaleDateString(Qt.locale(), "ddd d MMM").replace(/\./g, "")
                font.pixelSize: 15
                color: Accent.pillSoft
            }
            Row {
                visible: weather.ready && Plasmoid.configuration.showWeather
                height: parent.height
                spacing: 7
                Ico { anchors.verticalCenter: parent.verticalCenter; name: "weather-" + (weather.data?.icon ?? "clear-day"); color: Accent.pillInk }
                Txt { height: parent.height; text: Math.round(weather.data?.temp ?? 0) + "°"; font.pixelSize: 15; color: Accent.pillSoft }
            }
            Row {
                id: soon
                visible: Plasmoid.configuration.showNext && planner.next !== null
                height: parent.height
                spacing: 7
                Ico { anchors.verticalCenter: parent.verticalCenter; name: "calendar"; width: 16; height: 16; color: Accent.pillColor }
                Txt { height: parent.height; width: Math.min(implicitWidth, 160); elide: Text.ElideRight; text: planner.next?.title || i18n("(No title)"); font.pixelSize: 15; weight: Font.Medium; color: Accent.pillInk }
                Txt { height: parent.height; text: planner.minutes > 0 ? i18n("in %1 min", planner.minutes) : i18n("now"); font.pixelSize: 15; color: Accent.pillSoft }
            }
            Row {
                visible: Plasmoid.configuration.showMusic && player.playing && !soon.visible
                height: parent.height
                spacing: 7
                Ico { anchors.verticalCenter: parent.verticalCenter; name: "music"; width: 16; height: 16; color: Accent.pillColor }
                Txt { height: parent.height; width: Math.min(implicitWidth, 160); elide: Text.ElideRight; text: player.track; font.pixelSize: 15; color: Accent.pillSoft }
            }
            Row {
                visible: notices.working
                height: parent.height
                spacing: 7
                Arc { anchors.verticalCenter: parent.verticalCenter; percent: notices.jobs.jobsPercentage }
                Txt { height: parent.height; text: notices.jobs.jobsPercentage + "%"; font.pixelSize: 15; color: Accent.pillSoft }
            }
            Ico { visible: sensors.mic.length > 0; anchors.verticalCenter: parent.verticalCenter; name: sensors.source?.muted ? "mic-off" : "mic"; color: Accent.pillColor }
            Ico { visible: sensors.camera.length > 0; anchors.verticalCenter: parent.verticalCenter; name: "video"; color: Accent.pillColor }
            Rectangle {
                visible: notices.unread > 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, count.implicitWidth + 12)
                height: 20
                radius: 10
                color: Accent.pillColor
                Txt { id: count; anchors.centerIn: parent; text: notices.unread > 99 ? "99+" : notices.unread; font.pixelSize: 12; weight: Font.DemiBold; color: Accent.pillText }
            }
        }

        // Volume, brightness and short messages
        Fade {
            id: flashRow
            on: bar.mode === "flash"
            spacing: 12
            property var last: null
            Connections { target: root; function onFlashChanged() { if (root.flash) flashRow.last = root.flash } }
            Ico { anchors.verticalCenter: parent.verticalCenter; name: flashRow.last?.icon ?? "sun"; width: 20; height: 20; color: Accent.pillInk }
            Rectangle {
                visible: flashRow.last?.percent !== undefined
                anchors.verticalCenter: parent.verticalCenter
                width: line.implicitWidth - 20 - 34 - 24
                height: 8
                radius: 4
                color: Accent.pillVeil(0.2)
                Rectangle {
                    width: Math.max(8, parent.width * Math.min(100, flashRow.last?.percent ?? 0) / 100)
                    height: 8
                    radius: 4
                    color: Accent.pillColor
                    Behavior on width { NumberAnimation { duration: 90 } }
                }
            }
            Txt { visible: flashRow.last?.percent !== undefined; height: parent.height; width: 34; horizontalAlignment: Text.AlignRight; text: flashRow.last?.percent ?? ""; font.pixelSize: 15; weight: Font.Medium; color: Accent.pillInk }
            Txt { id: flashText; visible: flashRow.last?.text !== undefined; height: parent.height; width: Math.min(implicitWidth, 340); elide: Text.ElideRight; text: flashRow.last?.text ?? ""; font.pixelSize: 15; color: Accent.pillInk }
        }

        // The newest notification
        Fade {
            id: message
            on: bar.mode === "alert"
            spacing: 10
            property var icon: ""
            property string summary
            property string body
            Binding { target: message; when: bar.alert !== null; property: "icon"; value: bar.alert?.icon; restoreMode: Binding.RestoreNone }
            Binding { target: message; when: bar.alert !== null; property: "summary"; value: bar.alert?.summary ?? ""; restoreMode: Binding.RestoreNone }
            Binding { target: message; when: bar.alert !== null; property: "body"; value: bar.alert?.body ?? ""; restoreMode: Binding.RestoreNone }
            Kirigami.Icon { anchors.verticalCenter: parent.verticalCenter; source: message.icon; width: 22; height: 22 }
            Txt { height: parent.height; width: Math.min(implicitWidth, 220); elide: Text.ElideRight; text: message.summary; font.pixelSize: 15; weight: Font.DemiBold; color: Accent.pillInk }
            Txt { visible: text; height: parent.height; width: Math.min(implicitWidth, 260); elide: Text.ElideRight; text: message.body; font.pixelSize: 15; color: Accent.pillSoft }
        }
    }

    fullRepresentation: Item {
        id: popup
        Layout.preferredWidth: 936
        Layout.preferredHeight: Math.max(400, sheet.implicitHeight + 32)
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        // While a window is maximized, Plasma joins the popup to the bar and squares its top corners.
        // The gap that it normally leaves keeps them round.
        Binding {
            target: popup.Window.window
            when: popup.Window.window?.objectName === "popupWindow"
            property: "margin"
            value: Kirigami.Units.largeSpacing
            restoreMode: Binding.RestoreNone
        }

        // Opens on today, with the calendar first when there is an event soon or nothing else to show.
        function reset() {
            month.offset = 0
            side.day = root.now
            side.planning = planner.connected && (planner.next !== null || notices.history.count === 0)
        }
        Component.onCompleted: reset()
        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) popup.reset() }
        }

        Activity {
            id: side
            alerts: notices
            inUse: sensors
            agenda: planner
            today: root.now
            onSetUp: Plasmoid.internalAction("configure").trigger()
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 16 }
            width: 300
            onHandled: root.expanded = false
        }

        ColumnLayout {
            id: sheet
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; leftMargin: 332 }
            spacing: 16

            RowLayout {
                spacing: 12
                ColumnLayout {
                    Layout.alignment: Qt.AlignTop
                    Layout.leftMargin: 6
                    spacing: 0
                    Txt { text: root.time; font.pixelSize: 72; weight: Font.Light; Layout.topMargin: -12 }
                    Txt { text: root.now.toLocaleDateString(Qt.locale(), "dddd d MMMM"); font.pixelSize: 17; color: Accent.soft }

                    RowLayout {
                        Layout.topMargin: 20
                        Layout.bottomMargin: 22
                        spacing: 14
                        Ico {
                            implicitWidth: 32
                            implicitHeight: 32
                            name: weather.ready ? "weather-" + weather.data.icon : "map-pin"
                        }
                        ColumnLayout {
                            spacing: 2
                            Txt {
                                text: weather.ready ? Math.round(weather.data.temp) + "°  " + weather.data.condition
                                    : weather.needsCity ? i18n("Choose your city") : i18n("No weather right now")
                                font.pixelSize: 17
                            }
                            Txt {
                                visible: weather.ready
                                text: weather.ready ? i18n("High %1°  Low %2°  ·  %3", weather.data.temp_max, weather.data.temp_min, weather.data.city) : ""
                                font.pixelSize: 13
                                color: Accent.dim
                                elide: Text.ElideRight
                                Layout.maximumWidth: 210
                            }
                        }
                        TapHandler { onTapped: Plasmoid.internalAction("configure").trigger() }
                    }

                    Row {
                        spacing: 28
                        Ring { label: i18n("CPU"); percent: system.cpu }
                        Ring { label: i18n("Memory"); percent: system.memory }
                        Ring { label: i18n("Disk"); percent: system.disk }
                    }
                }
                Item { Layout.fillWidth: true }
                Month {
                    id: month
                    today: root.now
                    agenda: planner
                    picked: side.planning ? side.day : null
                    onPick: day => { side.day = day; side.planning = true }
                    Layout.alignment: Qt.AlignTop
                    Layout.fillWidth: false
                }
            }

            Forecast {
                visible: weather.ready && (weather.data.daily?.length ?? 0) > 0
                info: weather.data
                Layout.fillWidth: true
            }

            Rectangle {
                visible: player.present
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                radius: 20
                color: Accent.veil(0.08)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    anchors.rightMargin: 14
                    spacing: 12
                    Rectangle {
                        id: cover
                        implicitWidth: 44
                        implicitHeight: 44
                        radius: 12
                        color: Accent.veil(0.12)
                        Ico { anchors.centerIn: parent; name: "music"; visible: art.status !== Image.Ready }
                        Image {
                            id: art
                            anchors.fill: parent
                            source: player.art
                            sourceSize: Qt.size(88, 88)
                            fillMode: Image.PreserveAspectCrop
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: coverMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                        }
                        Rectangle { id: coverMask; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Txt { Layout.fillWidth: true; text: player.track; weight: Font.Medium; font.pixelSize: 15; elide: Text.ElideRight }
                        Txt { Layout.fillWidth: true; text: player.artist; visible: text; font.pixelSize: 13; color: Accent.dim; elide: Text.ElideRight }
                    }
                    RoundButton { icon: "skip-back"; label: i18n("Previous"); enabled: player.source?.canGoPrevious ?? false; onClicked: player.source.Previous() }
                    RoundButton { icon: player.playing ? "pause" : "play"; label: player.playing ? i18n("Pause") : i18n("Play"); onClicked: player.source.PlayPause() }
                    RoundButton { icon: "skip-forward"; label: i18n("Next"); enabled: player.source?.canGoNext ?? false; onClicked: player.source.Next() }
                }
            }
        }
    }
}
