import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg

// The label of a Blackbox style behind everything in the panel of `widget`. Each island and the dock has one, made by
// the Cove widget in it. It also gives the other widgets there (tray, app menu) the text color of the label.
KSvg.FrameSvgItem {
    id: backing
    required property Item widget
    property int inset: 6 // room above and below
    property int before: 6 // and at the ends, to stay clear of the curves
    property int after: 6

    property Item panel: null // the containment, which all widgets in the panel are in
    function find() {
        let item = widget
        while (item && item.layoutManager === undefined) item = item.parent
        if (item) panel = item
    }
    Component.onCompleted: find()
    Connections { target: backing.widget; function onParentChanged() { Qt.callLater(backing.find) } }

    parent: panel
    z: -1
    visible: Accent.clockLabel && panel !== null
    imagePath: Accent.clockLabel ? "widgets/cove-pill" : ""
    prefix: "clock"
    x: before
    y: inset
    width: panel ? panel.width - before - after : 0
    height: panel ? panel.height - 2 * inset : 0

    Image { // every second line is darker; the first and last 15 are in the style's picture
        visible: Accent.dockLines && backing.prefix == "dock" // the label of the taller islands at the bottom
        anchors { fill: parent; topMargin: 15; bottomMargin: 15; leftMargin: 1; rightMargin: 1 }
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
        smooth: false
        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='8' height='2'><rect width='8' height='1' fill='%23000' fill-opacity='.25'/></svg>"
    }

    readonly property bool tinted: Accent.styled && panel !== null
    onTintedChanged: tint(tinted)
    function tint(on) {
        if (!panel) return
        panel.Kirigami.Theme.inherit = !on
        panel.Kirigami.Theme.colorSet = on ? Kirigami.Theme.Complementary : Kirigami.Theme.Window
    }
    Component.onDestruction: tint(false)

    readonly property var menuTypes: ["org.kde.plasma.kickoff", "org.kde.plasma.kicker"]
    MenuGlow { menu: Array.from(backing.widget?.parent?.parent?.children ?? []).find(box => backing.menuTypes.includes(box.applet?.plasmoid?.pluginName))?.applet ?? null }
}
