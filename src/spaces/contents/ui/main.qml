import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.taskmanager as TaskManager
import "../../../io.github.jesterace.cove.dock/contents/accent"

// The workspaces as dots, numbers or names. The current one is in a blue pill.
PlasmoidItem {
    id: root

    readonly property int look: Plasmoid.configuration.look // 0: dots, 1: numbers, 2: names
    readonly property int dotSize: Plasmoid.configuration.dotSize
    readonly property int current: Math.max(0, info.desktopIds.indexOf(info.currentDesktop))

    function activate(index) {
        if (index === current || index < 0 || index >= info.numberOfDesktops) return
        const args = " org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop " + (index + 1)
        runner.connectSource("sh -c 'for q in qdbus6 qdbus-qt6 qdbus; do command -v $q >/dev/null && exec $q" + args + "; done'")
    }

    function step(by) {
        const count = info.numberOfDesktops
        activate(Plasmoid.configuration.wrap ? (current + by + count) % count : current + by)
    }

    preferredRepresentation: fullRepresentation
    toolTipMainText: info.desktopNames[current] ?? ""

    TaskManager.VirtualDesktopInfo { id: info }
    Backing { widget: root; after: 22 }

    // The app menu next to the dots has Cove's own icon, which is white. A Blackbox style can need another color.
    function find(item, depth) {
        if (!item || depth < 0) return null
        if (item.isMask !== undefined && String(item.source).includes("cove.spaces/contents/icons/launcher.svg")) return item
        for (const child of item.children) {
            const found = find(child, depth - 1)
            if (found) return found
        }
        return null
    }
    function tint() {
        const icon = find(root.Window.window?.contentItem, 20)
        if (icon) icon.isMask = Qt.binding(() => Accent.styled)
    }
    Timer { id: settle; interval: 300; running: true; onTriggered: root.tint() }
    Connections { target: Accent; function onStyledChanged() { settle.restart() } }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    fullRepresentation: MouseArea {
        id: area
        property int wheel: 0
        Layout.minimumWidth: dots.implicitWidth + 12
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        onWheel: event => {
            if (!Plasmoid.configuration.scroll) return
            wheel += event.angleDelta.y
            if (Math.abs(wheel) >= 120) {
                root.step(wheel > 0 ? -1 : 1)
                wheel = 0
            }
        }

        Row {
            id: dots
            anchors.centerIn: parent
            Repeater {
                model: info.numberOfDesktops
                MouseArea {
                    id: dot
                    required property int index
                    readonly property bool active: index === root.current
                    width: mark.width + (root.look === 0 ? 10 : 4)
                    height: area.height
                    hoverEnabled: true
                    onClicked: root.activate(index)
                    Accessible.role: Accessible.Button
                    Accessible.name: info.desktopNames[index] ?? ""
                    Accessible.onPressAction: root.activate(index)
                    Rectangle {
                        id: mark
                        anchors.centerIn: parent
                        width: root.look > 0 ? Math.max(height, name.width + 14) : dot.active ? root.dotSize + 18 : root.dotSize
                        height: root.look > 0 ? 22 : root.dotSize
                        radius: height / 2
                        color: dot.active ? Accent.pillColor : root.look > 0 ? (dot.containsMouse ? Accent.pillVeil(0.2) : "transparent")
                            : dot.containsMouse ? Accent.pillVeil(0.8) : Accent.pillVeil(0.45)
                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Txt {
                            id: name
                            visible: root.look > 0
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 140)
                            elide: Text.ElideRight
                            text: root.look === 2 ? info.desktopNames[dot.index] ?? "" : dot.index + 1
                            font.pixelSize: 14
                            weight: dot.active ? Font.DemiBold : Font.Medium
                            color: dot.active ? Accent.pillText : Accent.pillSoft
                        }
                    }
                }
            }
        }
    }
}
