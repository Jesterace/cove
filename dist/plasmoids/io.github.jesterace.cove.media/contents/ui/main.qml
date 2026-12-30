import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Cover, title and buttons of the current media player in the bar; seeking, volume and more in the popup.
PlasmoidItem {
    id: root

    readonly property var source: players.currentPlayer
    readonly property string track: source?.track ?? ""
    readonly property string artist: source?.artist ?? ""
    readonly property string album: source?.album ?? ""
    readonly property url art: source?.artUrl ?? ""
    readonly property bool present: track.length > 0
    readonly property bool playing: present && source.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property real length: present ? source.length : 0 // microseconds, 0 for a live stream
    readonly property real position: present ? Math.min(length, source.position) : 0
    readonly property bool several: rows.count > 2 // the first row is "the one that plays"

    preferredRepresentation: compactRepresentation
    toolTipMainText: present ? track : i18n("Nothing playing")
    toolTipSubText: artist

    Mpris.Mpris2Model { id: players }
    Instantiator { id: rows; model: players; delegate: QtObject {} }
    Timer {
        interval: root.expanded ? 1000 : 4000
        repeat: true
        triggeredOnStart: true
        running: root.playing && root.length > 0 && (root.expanded || (Plasmoid.configuration.showProgress && !root.tucked))
        onTriggered: root.source?.updatePosition()
    }

    function clock(us) {
        const s = Math.max(0, Math.floor(us / 1000000)), pad = n => String(n).padStart(2, "0")
        return s >= 3600 ? Math.floor(s / 3600) + ":" + pad(Math.floor(s / 60) % 60) + ":" + pad(s % 60) : Math.floor(s / 60) + ":" + pad(s % 60)
    }

    // ------------------------------------------------------------ out of the way without a player
    // The panel hides at the edge of the screen; the mouse in the corner still brings it up.
    readonly property var panel: Window.window
    readonly property bool tucked: Plasmoid.configuration.tucked
    readonly property bool wanted: Plasmoid.configuration.hideIdle && !present && !root.expanded // whether it should be hidden
    onWantedChanged: { settle.interval = wanted ? 4000 : 50; settle.restart() } // players are briefly gone between two tracks
    Timer { id: settle; interval: 4000; running: true; onTriggered: root.tuck() }
    function tuck() {
        if (panel?.visibilityMode === undefined || wanted === tucked) return
        if (wanted) Plasmoid.configuration.shownMode = panel.visibilityMode
        Plasmoid.configuration.tucked = wanted
        panel.visibilityMode = wanted ? 1 : Plasmoid.configuration.shownMode // 1: auto hide
    }
    // The curves only fit a panel that touches the edge of the screen.
    function attach() { if (panel?.floating === true) panel.floating = false }
    Connections { target: root.panel; ignoreUnknownSignals: true; function onFloatingChanged() { Qt.callLater(root.attach) } }

    Backing { widget: root; prefix: "dock"; inset: 5; before: 22 }

    component BarButton: Rectangle {
        id: button
        property string icon
        property string label
        property int glyph: 18
        signal clicked
        width: 34
        height: 34
        radius: 17
        color: area.pressed ? Accent.pillVeil(0.25) : area.containsMouse ? Accent.pillVeil(0.16) : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: clicked()
        Ico { anchors.centerIn: parent; name: button.icon; color: Accent.pillInk; width: button.glyph; height: button.glyph; opacity: button.enabled ? 1 : 0.35 }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
    }

    compactRepresentation: MouseArea {
        id: bar
        Layout.minimumWidth: line.implicitWidth + 12
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        property bool wasExpanded: false
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onPressed: wasExpanded = root.expanded
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.source?.PlayPause()
            else root.expanded = !wasExpanded
        }
        onWheel: event => {
            const step = Plasmoid.configuration.scrollStep
            if (step > 0 && root.present) root.source.changeVolume((event.angleDelta.y > 0 ? step : -step) / 100, true)
        }
        Accessible.role: Accessible.Button
        Accessible.name: root.present ? root.track : Plasmoid.title
        Accessible.onPressAction: root.expanded = !root.expanded

        HoverHandler { id: hover }

        Row {
            id: line
            anchors.centerIn: parent
            spacing: 10
            Cover {
                visible: Plasmoid.configuration.showCover || !root.present
                anchors.verticalCenter: parent.verticalCenter
                width: 38
                height: 38
                radius: 10
                art: root.art
                ink: Accent.pillInk
                veil: Accent.pillVeil(0.12)
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                readonly property int limit: Plasmoid.configuration.titleWidth
                // The island keeps its width while it is in use. Otherwise the buttons, and the popup, would move
                // away from the mouse with every next track.
                readonly property real wish: root.present ? Math.max(80, Math.min(limit, Math.max(title.implicitWidth, by.visible ? by.implicitWidth : 0))) : title.implicitWidth
                readonly property bool held: root.present && (hover.hovered || root.expanded)
                onWishChanged: Qt.callLater(fit)
                onHeldChanged: Qt.callLater(fit)
                onLimitChanged: width = wish
                Component.onCompleted: width = wish
                function fit() { if (!held) width = wish }
                Txt { id: title; width: parent.width; elide: Text.ElideRight; text: root.present ? root.track : i18n("Nothing playing"); font.pixelSize: 14; weight: Font.Medium; color: Accent.pillInk }
                Txt { id: by; visible: text && root.present && Plasmoid.configuration.showArtist; width: parent.width; elide: Text.ElideRight; text: root.artist; font.pixelSize: 12; color: Accent.pillSoft }
                Item { visible: progress.visible; width: 1; height: 4 }
                Rectangle {
                    id: progress
                    visible: Plasmoid.configuration.showProgress && root.length > 0
                    width: parent.width
                    height: 3
                    radius: 1.5
                    color: Accent.pillVeil(0.2)
                    Rectangle { width: Math.max(3, parent.width * root.position / Math.max(1, root.length)); height: 3; radius: 1.5; color: Accent.pillColor }
                }
            }
            Row {
                visible: root.present
                anchors.verticalCenter: parent.verticalCenter
                BarButton { visible: Plasmoid.configuration.showSkip; icon: "skip-back"; label: i18n("Previous"); enabled: root.source?.canGoPrevious ?? false; onClicked: root.source.Previous() }
                BarButton { icon: root.playing ? "pause" : "play"; glyph: 22; label: root.playing ? i18n("Pause") : i18n("Play"); onClicked: root.source.PlayPause() }
                BarButton { visible: Plasmoid.configuration.showSkip; icon: "skip-forward"; label: i18n("Next"); enabled: root.source?.canGoNext ?? false; onClicked: root.source.Next() }
            }
        }
    }

    fullRepresentation: Item {
        id: popup
        Layout.preferredWidth: 320
        Layout.preferredHeight: sheet.implicitHeight + 32
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        // As in the middle island: the gap keeps the popup's corners round while a window is maximized.
        Binding {
            target: popup.Window.window
            when: popup.Window.window?.objectName === "popupWindow"
            property: "margin"
            value: Kirigami.Units.largeSpacing
            restoreMode: Binding.RestoreNone
        }

        ColumnLayout {
            id: sheet
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 14

            Cover { Layout.fillWidth: true; Layout.preferredHeight: 200; radius: 16; art: root.art }

            ColumnLayout {
                spacing: 2
                Txt { Layout.fillWidth: true; text: root.present ? root.track : i18n("Nothing playing"); font.pixelSize: 18; weight: Font.DemiBold; elide: Text.ElideRight }
                Txt { Layout.fillWidth: true; visible: text; text: [root.artist, root.album].filter(x => x).join("  ·  "); font.pixelSize: 14; color: Accent.dim; elide: Text.ElideRight }
            }

            ColumnLayout {
                visible: root.length > 0
                spacing: 2
                MouseArea {
                    id: seek
                    Layout.fillWidth: true
                    implicitHeight: 20
                    enabled: root.source?.canSeek ?? false
                    activeFocusOnTab: enabled
                    Accessible.role: Accessible.Slider
                    Accessible.name: i18n("Position")
                    property real target: 0 // 0 to 1, while dragging
                    readonly property real shown: pressed ? target : root.position / Math.max(1, root.length)
                    function aim(mouse) { target = Math.max(0, Math.min(1, mouse.x / width)) }
                    function go(us) { root.source.position = Math.max(0, Math.min(root.length, us)) }
                    onPressed: mouse => aim(mouse)
                    onPositionChanged: mouse => aim(mouse)
                    onReleased: go(target * root.length)
                    Keys.onLeftPressed: go(root.position - 5000000)
                    Keys.onRightPressed: go(root.position + 5000000)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: seek.pressed || seek.activeFocus ? 8 : 6
                        radius: height / 2
                        color: Accent.veil(0.15)
                        Rectangle { width: Math.max(height, parent.width * seek.shown); height: parent.height; radius: height / 2; color: Accent.color }
                    }
                }
                RowLayout {
                    Txt { text: root.clock(seek.pressed ? seek.target * root.length : root.position); font.pixelSize: 12; color: Accent.dim }
                    Item { Layout.fillWidth: true }
                    Txt { text: root.clock(root.length); font.pixelSize: 12; color: Accent.dim }
                }
            }

            RowLayout {
                visible: root.present
                Layout.alignment: Qt.AlignHCenter
                spacing: 12
                component Mode: RoundButton { // lit up while it is on
                    property bool on
                    Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } width: 4; height: 4; radius: 2; color: Accent.color; visible: parent.on }
                }
                Mode {
                    icon: "shuffle"; iconSize: 16; label: i18n("Shuffle")
                    enabled: (root.source?.canControl ?? false) && root.source.shuffle !== Mpris.ShuffleStatus.Unknown
                    on: enabled && root.source.shuffle === Mpris.ShuffleStatus.On
                    onClicked: root.source.shuffle = on ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
                }
                RoundButton { icon: "skip-back"; label: i18n("Previous"); enabled: root.source?.canGoPrevious ?? false; onClicked: root.source.Previous() }
                RoundButton { implicitWidth: 48; implicitHeight: 48; iconSize: 24; icon: root.playing ? "pause" : "play"; label: root.playing ? i18n("Pause") : i18n("Play"); onClicked: root.source.PlayPause() }
                RoundButton { icon: "skip-forward"; label: i18n("Next"); enabled: root.source?.canGoNext ?? false; onClicked: root.source.Next() }
                Mode {
                    icon: root.source?.loopStatus === Mpris.LoopStatus.Track ? "repeat-1" : "repeat"; iconSize: 16; label: i18n("Repeat")
                    enabled: (root.source?.canControl ?? false) && root.source.loopStatus !== Mpris.LoopStatus.Unknown
                    on: enabled && root.source.loopStatus !== Mpris.LoopStatus.None
                    onClicked: root.source.loopStatus = !on ? Mpris.LoopStatus.Playlist : root.source.loopStatus === Mpris.LoopStatus.Playlist ? Mpris.LoopStatus.Track : Mpris.LoopStatus.None
                }
            }

            Level {
                visible: root.present && (root.source?.canControl ?? false)
                property real before: 0.5
                icon: value > 0 ? "volume-2" : "volume-x"
                label: i18n("Volume of this player")
                value: Math.round(Math.min(1, root.source?.volume ?? 0) * 100)
                dim: value === 0
                onMoved: v => root.source.volume = v / 100
                onIconClicked: {
                    if (value > 0) { before = value / 100; root.source.volume = 0 }
                    else root.source.volume = before
                }
            }

            // Which player this is. With more than one, a click goes to the next.
            Rectangle {
                visible: root.present
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 16
                color: !root.several ? "transparent" : next.containsMouse ? Accent.veil(0.18) : Accent.veil(0.1)
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Kirigami.Icon { anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: root.source?.iconName ?? "" }
                    Txt { height: 16; text: root.source?.identity ?? ""; font.pixelSize: 13; color: Accent.dim; width: Math.min(implicitWidth, 200); elide: Text.ElideRight }
                    Ico { visible: root.several; anchors.verticalCenter: parent.verticalCenter; name: "chevron-right"; width: 14; height: 14; color: Accent.dim }
                }
                MouseArea {
                    id: next
                    anchors.fill: parent
                    enabled: root.several
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Next player")
                    onClicked: {
                        const now = players.currentPlayer
                        for (let i = 1; i <= rows.count; i++) { // the row in front stands for one of the others
                            players.currentIndex = Math.max(1, (players.currentIndex + 1) % rows.count)
                            if (players.currentPlayer?.identity !== now?.identity || players.currentPlayer?.instancePid !== now?.instancePid) break
                        }
                    }
                }
            }
        }
    }
}
