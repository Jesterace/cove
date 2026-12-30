import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import "../accent"

// Draws the moving icons. Only on screen while something moves, and clicks go through it.
Window {
    id: overlay
    property var dock: null
    readonly property var panel: dock?.panel ?? null
    readonly property int above: dock ? Math.max(dock.hoverSize - dock.iconSize, dock.bounceHeight) + 24 : 0
    property bool drawn: false
    readonly property bool moving: dock?.moving ?? false

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    screen: panel ? Qt.application.screens.find(s => s.name === panel.screen?.name) ?? Qt.application.screens[0] : Qt.application.screens[0]
    width: screen.width // stays put when the dock gets wider or narrower
    height: panel ? panel.height + above : 1

    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.scope: "dock" // so window effects, rules and tiling scripts leave it alone

    onMovingChanged: {
        if (moving) {
            leave.stop()
            visible = true
        } else {
            drawn = false // the panel's own icons come back first
            leave.restart()
        }
    }
    Timer { id: leave; interval: 60; onTriggered: overlay.visible = false }
    onFrameSwapped: if (moving && !drawn) drawn = true

    Repeater {
        model: overlay.dock?.tasks.length ?? 0
        Item {
            id: icon
            required property int index
            readonly property var entry: overlay.dock.tasks[index] ?? null
            readonly property Item task: entry?.task ?? null
            readonly property Item box: entry?.box ?? null
            readonly property var cell: overlay.dock.cells[index] ?? null
            readonly property var place: overlay.dock.places[index] ?? null
            readonly property real jump: overlay.dock.bounces[entry?.app]?.jump ?? 0

            x: (overlay.panel?.x ?? 0) - overlay.screen.virtualX + (cell?.x ?? 0) + (cell ? (cell.w - width) / 2 : 0) + (place?.move ?? 0)
            y: overlay.above + (cell?.y ?? 0) + (cell ? (cell.h - height) / 2 : 0) - jump * overlay.dock.bounceHeight
            width: overlay.dock.iconSize
            height: overlay.dock.iconSize

            Binding { target: icon.box; property: "opacity"; value: overlay.drawn ? 0 : 1; when: icon.box !== null; restoreMode: Binding.RestoreNone }

            // The icon is drawn once, standing still at the full hover size, and the moving picture is a copy of it.
            // Kirigami.Icon snaps to whole pixels, which would make a moving icon tremble.
            Kirigami.Icon {
                id: drawing
                parent: overlay.contentItem
                width: Math.max(overlay.dock.hoverSize, overlay.dock.iconSize)
                height: width
                roundToIconSize: false
                Kirigami.Theme.inherit: false
                Kirigami.Theme.colorSet: Accent.styled ? Kirigami.Theme.Complementary : Kirigami.Theme.Window
                readonly property var decoration: icon.entry?.menu ? icon.box?.source : icon.task?.model?.decoration
                onDecorationChanged: if (decoration) source = decoration // keeps the last picture while an icon is replaced
                Component.onCompleted: if (decoration) source = decoration
            }
            ShaderEffectSource {
                readonly property real full: drawing.width / overlay.dock.iconSize
                sourceItem: drawing
                hideSource: true
                mipmap: true
                smooth: true
                width: drawing.width
                height: width
                x: (icon.width - width) / 2
                y: icon.height - height
                transformOrigin: Item.Bottom
                scale: (icon.place?.scale ?? 1) / full
            }

            // Unread count, which is part of the hidden icon in the panel
            Rectangle {
                readonly property var info: icon.task?.smartLauncherItem ?? null
                visible: info?.countVisible ?? false
                x: icon.width / 2 + icon.width / 2 * (icon.place?.scale ?? 1) - width
                y: icon.height - icon.height * (icon.place?.scale ?? 1)
                width: Math.max(18, number.implicitWidth + 10)
                height: 18
                radius: 9
                color: "#0E1F36" // like the panel's own
                Text { id: number; anchors.centerIn: parent; text: parent.info?.count > 99 ? "99+" : parent.info?.count ?? ""; color: "#FFFFFF"; font.pixelSize: 11; font.weight: Font.DemiBold }
            }
        }
    }
}
