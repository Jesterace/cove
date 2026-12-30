import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import "../accent"

// Adds hover zoom and a launch bounce to the task manager in the same panel, and the zoom to an app menu next to it. It sits at the end of the dock.
//
// A panel cannot draw outside its own window, so while something moves, the icons are drawn in a second,
// click-through window on top (Overlay.qml) and the ones in the panel are hidden. If a Plasma update changes
// the task manager so much that its icons are not found, the dock simply works without animations.
PlasmoidItem {
    id: root

    readonly property int iconSize: Plasmoid.configuration.iconSize
    readonly property int hoverSize: Math.max(iconSize, Plasmoid.configuration.hoverSize)
    readonly property int bounceHeight: Plasmoid.configuration.bounceHeight
    readonly property int bounceCount: Plasmoid.configuration.bounceCount // 0: until the app's window is there
    readonly property int barPadding: Accent.clockLabel ? 22 : 12 // height of the bar minus the icon size; more with the label of a Blackbox style

    readonly property var panel: Window.window
    property Item manager: null  // the task manager widget
    property Item list: null     // the item that holds its icons
    property var menus: []       // app menus in the same dock: [{ task, box, app, menu }]
    property var tasks: []       // all icons that move: [{ task, box, app }] and the menus, left to right
    property var cells: []       // where each of them is right now in the panel: { left, width }, and { x, y, w, h } of the icon

    // Mouse position along the dock, and how far the zoom is in (0 to 1)
    property real mouse: 0
    property real glide: 0 // follows the mouse, evened out over a few frames
    property bool sensed: false
    readonly property int over: tasks.findIndex(entry => entry.task?.containsMouse === true)
    readonly property bool menuOpen: menus.some(entry => entry.menu?.expanded === true)
    readonly property bool inside: !menuOpen && (sensed || over >= 0) // the sensor sometimes loses the mouse when a preview opens
    property real zoom: inside && hoverSize > iconSize ? 1 : 0
    Behavior on zoom { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    property var bounces: ({})   // the running bounces, by app
    readonly property int bouncing: Object.keys(bounces).length
    readonly property bool animated: overlay.status === Loader.Ready
    readonly property bool moving: zoom > 0 || bouncing > 0

    preferredRepresentation: fullRepresentation
    Plasmoid.status: bouncing > 0 ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.PassiveStatus // keeps a hiding dock in view

    fullRepresentation: Item {
        Layout.minimumWidth: 20
        Layout.preferredWidth: 20
        Layout.maximumWidth: 20
    }

    onZoomChanged: if (zoom === 0) glide = mouse
    onMouseChanged: if (zoom === 0) glide = mouse
    onOverChanged: if (!sensed && cells[over]) mouse = Math.max(cells[over].left, Math.min(cells[over].left + cells[over].width, mouse))

    // ------------------------------------------------------------ finding the icons
    function search(item, test, depth) {
        if (!item || depth < 0) return null
        if (test(item)) return item
        for (const child of item.children) {
            const found = search(child, test, depth - 1)
            if (found) return found
        }
        return null
    }

    function connect() {
        if (manager || !panel?.contentItem) return
        const isTask = item => item.tasksRoot !== undefined && item.model !== undefined && item.childCount !== undefined
        const first = search(panel.contentItem, isTask, 16)
        if (!first) return
        list = first.parent
        manager = first.tasksRoot
        leaving.createObject(manager)
        hover = sensor.createObject(panel.contentItem, { parent: panel.contentItem })
        collect()
        const plasmoid = manager.plasmoid
        if (plasmoid?.setInternalAction) {
            stockSettings = plasmoid.internalAction("configure")
            plasmoid.setInternalAction("configure", settings)
        }
    }

    function collect() {
        if (!list) return
        const found = []
        for (const task of list.children) {
            if (task.tasksRoot === undefined || !task.model) continue
            const box = search(task, item => typeof item.adjustMargin === "function", 4)
            if (!box) continue
            for (const icon of box.children) if (icon.roundToIconSize === true) icon.roundToIconSize = false // any size, not only 32, 48 or 64
            mark(task)
            found.push({ task: task, box: box, app: String(task.model.LauncherUrlWithoutIcon || task.model.AppId || "") })
        }
        findMenus()
        found.push(...menus)
        const left = entry => entry.task.mapToItem(panel.contentItem, 0, 0).x
        found.sort((a, b) => left(a) - left(b))
        const before = tasks
        if (found.length !== before.length || found.some((entry, i) => entry.task !== before[i].task || entry.app !== before[i].app)) tasks = found
        measure()

        for (const entry of found) {
            if (entry.menu) continue // only has the zoom
            const pinned = before.some(old => old.app === entry.app && old.launcher)
            const known = before.some(old => old.app === entry.app && old.starting)
            entry.launcher = entry.task.model.IsLauncher === true
            entry.starting = entry.task.model.IsStartup === true
            // Some apps open their window without announcing that they are starting.
            if (!known && (entry.starting || (pinned && !entry.launcher))) bounce(entry.app)
        }
        tasks.forEach((entry, i) => { entry.launcher = found[i].launcher; entry.starting = found[i].starting })
    }

    function measure() {
        if (!panel?.contentItem || !manager) return
        const now = tasks.filter(entry => entry.box && entry.task).map(entry => {
            const at = entry.box.mapToItem(panel.contentItem, 0, 0)
            return { left: entry.task.mapToItem(panel.contentItem, 0, 0).x, width: entry.task.width, x: at.x, y: at.y, w: entry.box.width, h: entry.box.height }
        })
        if (now.length !== cells.length || now.some((cell, i) => Object.keys(cell).some(key => cell[key] !== cells[i][key]))) cells = now
    }
    // Icons slide aside when an app opens or closes and while one is dragged.
    FrameAnimation {
        running: root.moving
        onTriggered: {
            const rest = root.mouse - root.glide
            if (rest !== 0) root.glide = Math.abs(rest) < 0.05 ? root.mouse : root.glide + rest * (1 - Math.exp(-frameTime / 0.03))
            if (settle.running) return
            if (root.cells.some((cell, i) => i > 0 && cell.left < root.cells[i - 1].left)) root.collect()
            root.measure()
        }
    }

    Timer { interval: 400; repeat: true; running: root.manager === null; triggeredOnStart: true; onTriggered: root.connect() }
    Connections {
        target: root.list
        function onChildrenChanged() { root.cover(); settle.restart() }
        function onWidthChanged() { settle.restart() }
    }
    // New icons start at the wrong end for a moment, so the old picture stays until they are in place.
    Timer { id: settle; interval: 50; onTriggered: root.collect() }
    function cover() {
        if (!overlay.item?.drawn) return
        for (const task of list.children) {
            const box = task.tasksRoot === undefined ? null : search(task, item => typeof item.adjustMargin === "function", 4)
            if (box) box.opacity = 0
        }
    }

    property var hover: null
    Component {
        id: sensor
        HoverHandler { // on the whole dock: an item on top would keep the mouse from the icons
            onHoveredChanged: {
                if (hovered && !settle.running) root.collect()
                root.sensed = hovered
            }
            onPointChanged: if (hovered) root.mouse = point.position.x
        }
    }
    Component {
        id: leaving
        QtObject {
            Component.onDestruction: { // the task manager was taken out of the panel
                root.hover?.destroy()
                root.hover = null
                root.sensed = false
                root.tasks = []
                root.menus = []
                root.list = null
                root.manager = null
            }
        }
    }

    // ------------------------------------------------------------ app menu
    readonly property var menuTypes: ["org.kde.plasma.kickoff", "org.kde.plasma.kicker", "org.kde.plasma.kickerdash"]
    function findMenus() {
        const found = []
        const walk = (item, depth) => {
            if (!item || depth < 0 || item === manager) return
            const menu = item.plasmoidItem
            if (menu && item.compactRepresentation) {
                const type = menu.plasmoid?.pluginName ?? ""
                const icon = menuTypes.includes(type) ? search(item.compactRepresentation, part => part.roundToIconSize !== undefined && part.visible, 6) : null
                if (icon) found.push({ task: item.compactRepresentation, box: icon, app: "menu:" + type + menu.plasmoid.id, menu: menu, area: item })
                return
            }
            for (const child of item.children) walk(child, depth - 1)
        }
        walk(panel.contentItem, 16)
        if (found.length === menus.length && found.every((entry, i) => entry.box === menus[i].box)) return
        for (const entry of found) {
            // As big as the other icons
            entry.box.roundToIconSize = false
            entry.box.Layout.maximumWidth = Qt.binding(() => root.iconSize)
            entry.box.Layout.maximumHeight = Qt.binding(() => root.iconSize)
            // Its name tag gets the look of the others, and can move up with them (see lift)
            if (!entry.area.mainItem) entry.area.mainItem = nameTag.createObject(entry.area, { area: entry.area })
        }
        menus = found
    }
    Component {
        id: nameTag
        Item {
            property var area
            Kirigami.Theme.inherit: false // it is on the tooltip, not on the label of the dock
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            visible: false
            implicitWidth: words.implicitWidth + 16
            implicitHeight: words.implicitHeight + 16
            Text {
                id: words
                anchors.centerIn: parent
                text: parent.area?.mainText ?? ""
                color: Kirigami.Theme.textColor
                font: Kirigami.Theme.defaultFont
            }
        }
    }

    // ------------------------------------------------------------ accent color
    // For the islands and the dock right away, and for the parts that Plasma draws itself through the style's color file.
    Binding { target: Accent; property: "chosen"; value: Plasmoid.configuration.accentColor }
    // A Plasma style made from a Blackbox style (see the Cove Styles widget) brings its own colors.
    KSvg.Svg {
        id: labels
        property bool styled: false
        function check() {
            styled = hasElement("cove-styled")
            Accent.clockLabel = styled && hasElement("clock-center")
            Accent.dockLines = styled && hasElement("dock-lines")
        }
        imagePath: "widgets/cove-pill"
        onRepaintNeeded: check()
        Component.onCompleted: check()
    }
    Backing {
        widget: root
        prefix: "dock"
        inset: 5
        before: 22
        after: 22
    }
    Item { id: plainColors; Kirigami.Theme.inherit: false; Kirigami.Theme.colorSet: Kirigami.Theme.Window }
    Item { id: labelColors; Kirigami.Theme.inherit: false; Kirigami.Theme.colorSet: Kirigami.Theme.Complementary }
    Binding { target: Accent; property: "styled"; value: labels.styled }
    Binding { target: Accent; property: "ink"; value: plainColors.Kirigami.Theme.textColor; when: labels.styled }
    Binding { target: Accent; property: "styleAccent"; value: plainColors.Kirigami.Theme.highlightColor; when: labels.styled }
    Binding { target: Accent; property: "pillInk"; value: labelColors.Kirigami.Theme.textColor; when: labels.styled }
    Binding { target: Accent; property: "stylePillAccent"; value: labelColors.Kirigami.Theme.focusColor; when: labels.styled }
    readonly property string accentCode: String(Plasmoid.configuration.accentColor).replace(/^#..(?=.{6}$)/, "#")
    onAccentCodeChanged: Qt.callLater(paint)
    function paint() {
        if (!/^#[0-9a-f]{6}$/i.test(accentCode)) return
        const script = decodeURIComponent(String(Qt.resolvedUrl("../scripts/accent.py")).replace("file://", ""))
        runner.connectSource("python3 '" + script.replace(/'/g, "'\\''") + "' '" + accentCode + "'")
    }
    Component.onCompleted: paint()
    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    // The lines under open apps. The style has its own, in white, for when this widget is not there. Its copy
    // without lines (cove-tasks) goes behind the icons that get one here.
    KSvg.Svg { id: plain; imagePath: "widgets/cove-tasks"; onRepaintNeeded: Qt.callLater(root.collect) }
    function mark(task) {
        const frame = Array.from(task.children).find(item => item.basePrefix !== undefined && item.imagePath !== undefined)
        if (!frame) return
        const ours = plain.hasElement("normal-center")
        const path = ours ? "widgets/cove-tasks" : "widgets/tasks"
        if (frame.imagePath !== path) frame.imagePath = path
        const old = Array.from(task.children).find(item => item.objectName === "coveMark")
        if (ours && !old) line.createObject(task, { frame: frame })
        else if (!ours && old) old.destroy()
    }
    Component {
        id: line
        Rectangle {
            property Item frame
            readonly property string state_: frame?.basePrefix ?? ""
            readonly property bool active: state_ === "focus" || state_ === "attention"
            objectName: "coveMark"
            // Its name or preview is on the tooltip, not on the label of the dock, so it keeps the plain text color.
            readonly property Item preview: parent?.mainItem ?? null
            onPreviewChanged: if (preview) {
                preview.Kirigami.Theme.inherit = false
                preview.Kirigami.Theme.colorSet = Kirigami.Theme.Window
            }
            visible: state_ !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Accent.clockLabel ? 7 : 3
            width: Math.max(8, parent.width - (active ? 30 : 42))
            height: 3
            radius: 1.5
            color: active ? Accent.pillColor : Accent.pillFaint(state_ === "minimized" ? 0.35 : 0.6)
            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }

    // ------------------------------------------------------------ zoom
    // The zoom is a wave around the mouse. Every icon's place depends only on its own distance to the mouse, so an
    // icon glides from one side to the other as the mouse passes, and icons further away than the reach stay still.
    readonly property var wave: {
        let cell = 0 // from one icon to the next
        cells.forEach((item, i) => {
            const menu = Boolean(tasks[i]?.menu)
            if (!menu) cell = Math.min(cell || item.width, item.width)
            const next = cells[i + 1]
            if (next && (menu || tasks[i + 1]?.menu)) {
                const step = Math.max(iconSize, next.left + next.width / 2 - item.left - item.width / 2)
                cell = Math.min(cell || step, step)
            }
        })
        if (!cell) return null
        const grow = hoverSize / iconSize - 1
        const reach = cell * 2.2
        const size = d => 1 + (Math.abs(d) < reach ? grow * (1 + Math.cos(Math.PI * d / reach)) / 2 : 0)
        const slide = d => Math.abs(d) < reach ? (d + reach / Math.PI * Math.sin(Math.PI * d / reach)) / 2 : Math.sign(d) * reach / 2 // sum of the wave
        // Slide just enough that big icons keep 6 pixels between them, with the mouse on an icon and between two.
        const on = (iconSize * (size(0) + size(cell)) / 2 + 6 - cell) / slide(cell)
        const between = (iconSize * size(cell / 2) + 6 - cell) / (2 * slide(cell / 2))
        const push = Math.max(0, on, between)
        return { size: size, move: d => push * slide(d) }
    }
    // For every icon: its scale, and how far it moves aside to make room.
    readonly property var places: {
        if (zoom === 0 || !wave) return []
        return cells.map(cell => {
            const distance = cell.left + cell.width / 2 - glide
            return { scale: 1 + (wave.size(distance) - 1) * zoom, move: wave.move(distance) * zoom }
        })
    }

    // ------------------------------------------------------------ launch bounce
    // Belongs to the app and not to its icon, because the icon is replaced when the window appears.
    function bounce(app) {
        if (!app || !animated || bounceHeight <= 0 || bounces[app]) return
        bounces = Object.assign({}, bounces, { [app]: jumper.createObject(root, { app: app }) })
    }
    function isStarting(app) { return tasks.some(entry => entry.app === app && entry.task?.model?.IsStartup === true) }
    Component {
        id: jumper
        QtObject {
            id: jumping
            property string app
            property real jump: 0 // 0 on the bar, 1 at the top
            property int done: 0
            property Animation animation: SequentialAnimation {
                running: true
                NumberAnimation { target: jumping; property: "jump"; from: 0; to: 1; duration: 280; easing.type: Easing.OutQuad }
                NumberAnimation { target: jumping; property: "jump"; from: 1; to: 0; duration: 280; easing.type: Easing.InQuad }
                PauseAnimation { duration: 40 }
                onFinished: {
                    jumping.done++
                    if (root.bounceCount > 0 ? jumping.done < root.bounceCount : root.isStarting(jumping.app)) { restart(); return }
                    const rest = Object.assign({}, root.bounces)
                    delete rest[jumping.app]
                    root.bounces = rest
                    jumping.destroy()
                }
            }
        }
    }

    Loader {
        id: overlay
        active: root.manager !== null && Qt.platform.pluginName.startsWith("wayland") // X11 windows take the mouse
        source: "Overlay.qml"
        onLoaded: item.dock = root
    }

    // Previews and names open above the panel, where the big icon is, so they move up while the zoom is on.
    readonly property int lift: hoverSize > iconSize ? Math.round(hoverSize - iconSize - barPadding / 2 + 8) : 0
    property var tip: null
    Timer {
        interval: 30
        repeat: true
        running: root.inside && root.animated && root.lift > 0
        onTriggered: {
            const entry = root.tasks.find(entry => entry.task?.containsMouse)
            const open = (entry?.area ?? entry?.task)?.mainItem?.Window.window ?? null
            if (!open || open.margin === undefined || open === root.panel) return
            root.tip = open
            if (open.margin !== root.lift) open.margin = root.lift
        }
    }
    onInsideChanged: if (!inside && tip) { release.restart() }
    Timer { // other widgets use the same window, but it stays put while the mouse is on a preview
        id: release
        interval: 400
        repeat: true
        onTriggered: {
            if (root.inside || !root.tip) { stop(); return }
            if (root.tip.visible) return
            root.tip.margin = 0
            root.tip = null
            stop()
        }
    }

    // ------------------------------------------------------------ settings
    // The icons fill the bar, so their size is the height of the panel. It can also be changed in Plasma's edit mode.
    onIconSizeChanged: Qt.callLater(resize)
    function resize() { if (ready && panel.thickness !== iconSize + barPadding) panel.thickness = iconSize + barPadding }
    property bool ready: false
    // Only when the bar still has the padding from last time is a change of its height a change of the icon size.
    function follow() {
        if (!ready) return
        if (Plasmoid.configuration.barPadding === barPadding) { Plasmoid.configuration.iconSize = panel.thickness - barPadding; return }
        Plasmoid.configuration.barPadding = barPadding
        resize()
    }
    onBarPaddingChanged: Qt.callLater(follow)
    Connections { target: root.panel; ignoreUnknownSignals: true; function onThicknessChanged() { Qt.callLater(root.follow) } }
    // The curves only fit a dock that touches the edge of the screen.
    function attach() { if (panel?.floating === true) panel.floating = false }
    Connections { target: root.panel; ignoreUnknownSignals: true; function onFloatingChanged() { Qt.callLater(root.attach) } }
    Timer { interval: 3000; running: true; onTriggered: { root.attach(); root.ready = root.panel?.thickness !== undefined; root.follow() } }

    property var stockSettings: null
    PlasmaCore.Action {
        id: settings
        text: i18n("Configure Cove Dock…")
        icon.name: "configure"
        onTriggered: root.Plasmoid.internalAction("configure").trigger()
    }
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("More Dock Settings…")
            icon.name: "configure"
            visible: root.stockSettings !== null
            onTriggered: root.stockSettings.trigger()
        }
    ]

    Component.onDestruction: {
        for (const entry of tasks) {
            if (entry.box) entry.box.opacity = 1
            for (const item of entry.task?.children ?? []) {
                if (item.objectName === "coveMark") item.destroy()
                else if (item.imagePath === "widgets/cove-tasks") item.imagePath = "widgets/tasks"
            }
        }
        for (const entry of menus) {
            if (entry.box) { entry.box.Layout.maximumWidth = Kirigami.Units.iconSizes.huge; entry.box.Layout.maximumHeight = Kirigami.Units.iconSizes.huge }
            if (entry.area) entry.area.mainItem = null
        }
        hover?.destroy()
        if (tip) tip.margin = 0
        if (manager && stockSettings) manager.plasmoid.setInternalAction("configure", stockSettings)
    }
}
