import QtQuick
import org.kde.kirigami as Kirigami

// Plasma marks the row under the mouse in an app menu with a faint grey. While a Blackbox style is on, that row gets
// the style's own highlight, with the text color that belongs to it. If a Plasma update changes the menu too much for
// this, the menu keeps the grey.
QtObject {
    id: glow
    property var menu: null // an app menu widget (Application Launcher or Application Menu)
    readonly property bool on: Accent.styled && menu !== null && menu.expanded === true

    property var lists: []
    property Timer looking: Timer { // lists come and go with submenus and searches
        interval: 60
        repeat: true
        running: glow.on
        triggeredOnStart: true
        onTriggered: glow.look()
    }
    property Instantiator rows: Instantiator {
        model: glow.lists
        QtObject {
            id: row
            required property var modelData
            readonly property Item current: modelData?.currentItem ?? null
            readonly property Item highlight: modelData?.highlightItem ?? null
            property Item lit: null
            property Item frame: null
            function light() {
                // One highlight that moves along the list, or one in every row. Without one (the tabs at the bottom)
                // the item keeps its look, because the text color belongs to the highlight. Nor does a row that can't be used.
                const found = Accent.styled && current?.enabled ? glow.frameIn(highlight, 2) ?? glow.frameIn(current.background, 3) : null
                const next = found ? current : null
                if (lit !== next) plain()
                lit = next
                if (!lit) { release(); return }
                lit.Kirigami.Theme.inherit = false
                lit.Kirigami.Theme.textColor = Qt.binding(() => row.modelData?.Kirigami.Theme.highlightedTextColor ?? Accent.ink)
                if (frame !== found) release()
                frame = found
                frame.prefix = "selected+hover"
                frame.opacity = 1
            }
            function plain() { if (lit) glow.plain(lit) }
            function release() {
                const mark = frame?.parent
                if (mark) {
                    frame.prefix = Qt.binding(() => mark.pressed ? (mark.hovered ? "selected+hover" : "selected") : mark.hovered ? "hover" : "normal")
                    frame.opacity = Qt.binding(() => mark.active ? 1 : 0.6)
                }
                frame = null
            }
            onCurrentChanged: Qt.callLater(light)
            onHighlightChanged: Qt.callLater(light)
            readonly property bool usable: current?.enabled ?? false
            onUsableChanged: Qt.callLater(light)
            readonly property bool styled: Accent.styled
            onStyledChanged: light()
            Component.onCompleted: light()
            Component.onDestruction: { plain(); release() }
        }
    }

    // Not back to inheriting it: Kirigami then leaves the text without a color. It is done here because the rows above
    // are replaced often, and a binding ends with the object that made it.
    function plain(item) { item.Kirigami.Theme.textColor = Qt.binding(() => Accent.ink) }

    function frameIn(item, depth) {
        if (!item || depth < 0) return null
        if (item.imagePath === "widgets/viewitem") return item
        for (const child of item.children) {
            const found = frameIn(child, depth - 1)
            if (found) return found
        }
        return null
    }
    function look() {
        const found = []
        const walk = (item, depth) => {
            if (!item || depth < 0) return
            if (item.highlightItem !== undefined && item.currentItem !== undefined) { found.push(item); return }
            if (item.imagePath === "widgets/viewitem") { // the favorites at the side: a highlight that is only there under the mouse
                const mark = item.parent
                if (mark?.hovered && item.prefix != "selected+hover") item.prefix = Qt.binding(() => Accent.styled ? "selected+hover" : mark.pressed ? "selected" : "hover")
                return
            }
            if (item.childDialog) walk(item.childDialog.mainItem, 12) // submenu
            for (const child of item.children) walk(child, depth - 1)
        }
        walk(menu.fullRepresentationItem, 20)
        if (found.length !== lists.length || found.some((list, i) => list !== lists[i])) lists = found
    }
}
