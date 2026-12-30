import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Dresses the islands and the dock in a Blackbox style. scripts/bbstyle.py makes a Plasma style of it and switches to that.
PlasmoidItem {
    id: root

    property var styles: []
    readonly property var hidden: Plasmoid.configuration.hidden.split("\n")
    property string current   // the file of the style in use, or empty for Cove's glass
    property int opacityNow: 100
    property string problem
    property bool busy: false
    property bool titleBars: true // whether window title bars follow the style
    property bool canTitleBars: true
    property bool appColors: false // whether apps get other colors while a style is on
    property string appLook: "style" // which ones: "style" or "blue"
    readonly property var glass: ({ name: i18n("Cove glass"), author: "", path: "", wallpaper: false, bar: { kind: "solid", a: "#10131A", b: "#10131A", edge: "#30343D" },
        clock: null, pillInk: "#FFFFFF", pillAccent: Accent.chosen })
    readonly property var active: styles.find(style => style.path === current) ?? null

    preferredRepresentation: compactRepresentation
    toolTipMainText: i18n("Blackbox styles")
    toolTipSubText: active?.name ?? glass.name

    readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("../scripts/bbstyle.py")).replace("file://", ""))
    function run(...words) {
        const quote = word => "'" + String(word).replace(/'/g, "'\\''") + "'"
        busy = true
        runner.connectSource(["python3", script, ...words].map(quote).join(" "))
    }
    function load() { run("list") }
    function use(path, opacity) {
        problem = ""
        if (path) run("apply", path, opacity)
        else run("reset")
    }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            const what = source.split("' '")[2]?.replace(/'$/, "")
            root.busy = connectedSources.length > 0
            if (result["exit code"] !== 0) {
                root.problem = String(result["stderr"]).trim().split("\n").pop() || i18n("That did not work.")
                return
            }
            if (what === "list") {
                const found = JSON.parse(result["stdout"])
                root.styles = found.styles
                root.current = found.current ?? ""
                root.opacityNow = found.opacity
                root.titleBars = found.titlebars
                root.canTitleBars = found.engine
                root.appColors = found.appcolors
                root.appLook = found.look
            } else if (what === "add") root.use(String(result["stdout"]).trim(), root.opacityNow)
            else if (what !== "wallpaper") root.load()
        }
    }
    Component.onCompleted: run("refresh")
    onExpandedChanged: if (root.expanded) { problem = ""; load() }

    FileDialog {
        id: chooser
        title: i18n("Choose a Blackbox or Fluxbox style file")
        nameFilters: [i18n("All files (*)")]
        onAccepted: { root.problem = ""; root.run("add", decodeURIComponent(String(selectedFile).replace("file://", ""))) }
    }

    // A switch that is there while a style is on
    component Choice: RowLayout {
        id: choice
        property string label
        property string note
        property bool can: true
        property bool on
        signal picked(bool on)
        visible: root.current !== ""
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt { Layout.fillWidth: true; text: choice.label; font.pixelSize: 13 }
            Txt { visible: text; Layout.fillWidth: true; wrapMode: Text.Wrap; text: choice.note; font.pixelSize: 12; color: Accent.dim }
        }
        QQC2.Switch {
            enabled: choice.can && !root.busy
            checked: choice.on && choice.can
            Accessible.name: choice.label
            onToggled: { root.problem = ""; choice.picked(checked) }
        }
    }

    compactRepresentation: MouseArea {
        property bool wasExpanded: false
        Layout.minimumWidth: 30
        Layout.preferredWidth: 30
        Layout.maximumWidth: 30
        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded
        Accessible.role: Accessible.Button
        Accessible.name: Plasmoid.title
        Accessible.onPressAction: root.expanded = !root.expanded
        Ico { anchors.centerIn: parent; name: "palette"; implicitWidth: 19; implicitHeight: 19; color: Accent.pillInk }
    }

    fullRepresentation: Item {
        id: popup
        Layout.preferredWidth: 340
        Layout.preferredHeight: sheet.implicitHeight + 24
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight
        Layout.maximumHeight: Layout.preferredHeight

        ColumnLayout {
            id: sheet
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            Txt { text: i18n("Blackbox styles"); font.pixelSize: 17; weight: Font.DemiBold; Layout.leftMargin: 6; Layout.topMargin: 2 }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 420)
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: [root.glass, ...root.styles.filter(style => style.path === root.current || !root.hidden.includes(style.path))]
                QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: list.contentHeight > list.height ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff }
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool chosen: modelData.path === root.current
                    function pick() { if (!chosen && !root.busy) root.use(modelData.path, root.opacityNow) }
                    width: list.width - (list.contentHeight > list.height ? 14 : 0)
                    height: 46
                    radius: 14
                    color: chosen ? Accent.veil(0.16) : mouse.containsMouse || activeFocus ? Accent.veil(0.1) : "transparent"
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.name
                    Accessible.checked: chosen
                    Accessible.onPressAction: pick()
                    Keys.onSpacePressed: pick()
                    Keys.onReturnPressed: pick()
                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 12 }
                        spacing: 12
                        Sample { look: row.modelData }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt { Layout.fillWidth: true; text: row.modelData.name; weight: Font.Medium; elide: Text.ElideRight }
                            Txt { Layout.fillWidth: true; visible: text && Plasmoid.configuration.authors; text: row.modelData.author; font.pixelSize: 12; color: Accent.dim; elide: Text.ElideRight }
                        }
                        Ico { visible: row.chosen; name: "check"; implicitWidth: 18; implicitHeight: 18 }
                    }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: row.pick() }
                }
            }

            RowLayout {
                visible: root.current !== ""
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 12
                Txt { text: i18n("Transparency"); font.pixelSize: 13 }
                QQC2.Slider {
                    id: slider
                    Layout.fillWidth: true
                    from: 0
                    to: 70
                    stepSize: 5
                    value: 100 - root.opacityNow
                    Accessible.name: i18n("Transparency")
                    onPressedChanged: if (!pressed) send()
                    onMoved: if (!pressed) later.restart()
                    function send() { if (100 - value !== root.opacityNow) root.use(root.current, 100 - value) }
                    Timer { id: later; interval: 400; onTriggered: slider.send() }
                }
                Txt { text: slider.value + "%"; font.pixelSize: 13; color: Accent.dim; Layout.minimumWidth: 34; horizontalAlignment: Text.AlignRight }
            }

            Choice {
                label: i18n("Window title bars")
                note: root.canTitleBars ? "" : i18n("Needs the package “aurorae”")
                can: root.canTitleBars
                on: root.titleBars
                onPicked: on => { root.titleBars = on; root.run("titlebars", on ? "on" : "off") }
            }
            Choice {
                label: i18n("App colors")
                note: i18n("Buttons, menus and selections")
                on: root.appColors
                onPicked: on => { root.appColors = on; root.run("appcolors", on ? "on" : "off") }
            }
            RowLayout {
                visible: root.current !== "" && root.appColors
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 8
                Repeater {
                    model: [{ look: "style", label: i18n("From the style") }, { look: "blue", label: i18n("Pale blue") }]
                    Action {
                        required property var modelData
                        readonly property bool chosen: modelData.look === root.appLook
                        Layout.preferredWidth: 1 // both the same width
                        icon: chosen ? "check" : ""
                        label: modelData.label
                        opacity: chosen ? 1 : 0.7
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: chosen
                        onClicked: if (!chosen && !root.busy) { root.problem = ""; root.appLook = modelData.look; root.run("appcolors", modelData.look) }
                    }
                }
            }

            Txt { visible: text; text: root.problem; Layout.fillWidth: true; Layout.leftMargin: 6; wrapMode: Text.Wrap; font.pixelSize: 13 }

            RowLayout {
                spacing: 8
                Action { icon: "plus"; label: i18n("Add a style…"); onClicked: { root.expanded = false; chooser.open() } }
                Action {
                    visible: root.active?.wallpaper ?? false
                    icon: "image"
                    label: i18n("Use its wallpaper")
                    onClicked: {
                        const screen = popup.Window.window?.screen
                        const scale = screen?.devicePixelRatio ?? 1
                        root.problem = ""
                        root.run("wallpaper", root.current, Math.round((screen?.width ?? 1920) * scale), Math.round((screen?.height ?? 1080) * scale))
                    }
                }
            }
        }
    }
}
