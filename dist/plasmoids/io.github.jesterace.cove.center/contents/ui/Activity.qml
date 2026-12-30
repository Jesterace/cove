import QtQuick
import QtQuick.Layouts
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NM
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Left side of the popup: microphone and camera use, running copies and downloads, notifications.
ColumnLayout {
    id: pane
    required property var alerts
    required property var inUse
    required property var agenda
    required property date today
    property date day: today // the day picked in the month
    property bool planning: false // shows the calendar instead of the notifications
    signal handled // something opened, so the popup can close
    signal setUp // open the settings
    spacing: 10

    component Tab: Txt {
        property bool on
        signal picked
        font.pixelSize: 16
        weight: Font.Medium
        color: on ? Accent.ink : area.containsMouse || activeFocus ? Accent.soft : Accent.veil(0.6)
        activeFocusOnTab: true
        Accessible.role: Accessible.PageTab
        Accessible.name: text
        Accessible.onPressAction: picked()
        Keys.onSpacePressed: picked()
        Keys.onReturnPressed: picked()
        MouseArea { id: area; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: parent.picked() }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.minimumHeight: 30
        spacing: 18
        Tab { text: i18n("Notifications"); on: !pane.planning; onPicked: pane.planning = false }
        Tab { text: i18n("Calendar"); on: pane.planning; onPicked: { pane.day = pane.today; pane.planning = true } }
        Item { Layout.fillWidth: true }
        Pill {
            visible: !pane.planning && pane.alerts.history.count > pane.alerts.jobs.activeJobsCount
            text: i18n("Clear")
            onClicked: pane.alerts.clear()
        }
    }

    Repeater {
        model: [
            { icon: "mic", apps: pane.inUse.mic, what: i18n("Using the microphone"), mute: true },
            { icon: "video", apps: pane.inUse.camera, what: i18n("Using the camera"), mute: false }
        ].filter(entry => entry.apps.length > 0)
        Rectangle {
            id: sensor
            required property var modelData
            readonly property bool muted: modelData.mute && (pane.inUse.source?.muted ?? false)
            Layout.fillWidth: true
            implicitHeight: 52
            radius: 18
            color: Accent.faint(0.2)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 12
                Ico { name: sensor.muted ? "mic-off" : sensor.modelData.icon }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt { Layout.fillWidth: true; text: sensor.modelData.apps.join(", "); weight: Font.Medium; elide: Text.ElideRight }
                    Txt { Layout.fillWidth: true; text: sensor.muted ? i18n("Microphone muted") : sensor.modelData.what; font.pixelSize: 12; color: Accent.dim; elide: Text.ElideRight }
                }
                Pill {
                    visible: sensor.modelData.mute && pane.inUse.source !== null
                    text: sensor.muted ? i18n("Unmute") : i18n("Mute")
                    onClicked: pane.inUse.source.muted = !pane.inUse.source.muted
                }
            }
        }
    }

    Events {
        visible: pane.planning
        Layout.fillWidth: true
        Layout.fillHeight: true
        agenda: pane.agenda
        today: pane.today
        day: pane.day
        onHandled: pane.handled()
        onSetUp: pane.setUp()
    }

    ListView {
        id: list
        visible: !pane.planning
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: pane.alerts.history
        boundsBehavior: Flickable.StopAtBounds
        Kirigami.WheelHandler { target: list }

        Column {
            anchors.centerIn: parent
            visible: list.count === 0
            spacing: 10
            Ico { anchors.horizontalCenter: parent.horizontalCenter; name: "bell"; width: 28; height: 28; opacity: 0.45 }
            Txt { text: i18n("Nothing new"); color: Accent.veil(0.6) }
        }

        delegate: Rectangle {
            id: card
            required property int index
            required property var model
            readonly property var where: pane.alerts.history.index(index, 0)
            readonly property bool job: model.type === NM.Notifications.JobType
            readonly property bool running: job && model.jobState !== NM.Notifications.JobStateStopped
            readonly property bool paused: job && model.jobState === NM.Notifications.JobStateSuspended
            readonly property var details: job ? model.jobDetails : null
            width: ListView.view.width
            implicitHeight: content.implicitHeight + 24
            radius: 18
            color: over.hovered ? Accent.veil(0.14) : Accent.veil(0.08)

            HoverHandler { id: over }
            TapHandler {
                enabled: card.job ? !card.running && !!card.details?.effectiveDestUrl?.toString() : card.model.hasDefaultAction
                onTapped: {
                    if (card.job) Qt.openUrlExternally(card.details.effectiveDestUrl)
                    else pane.alerts.history.invokeDefaultAction(card.where, card.model.resident ? NM.Notifications.None : NM.Notifications.Close)
                    pane.handled()
                }
            }

            RowLayout {
                id: content
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 12

                Kirigami.Icon {
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: 32
                    implicitHeight: 32
                    source: card.model.image || card.model.iconName || card.model.applicationIconName || (card.job ? "document-save" : "preferences-desktop-notification-bell")
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Txt { Layout.fillWidth: true; text: card.model.applicationName ?? ""; font.pixelSize: 12; color: Accent.dim; elide: Text.ElideRight }
                        Txt {
                            visible: !close.visible && !card.running
                            text: {
                                const when = isNaN(card.model.updated) ? card.model.created : card.model.updated
                                return when.toDateString() === new Date().toDateString() ? when.toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : when.toLocaleDateString(Qt.locale(), "d MMM")
                            }
                            font.pixelSize: 12
                            color: Accent.veil(0.6)
                        }
                        RoundButton {
                            id: close
                            visible: over.hovered && card.model.closable
                            implicitWidth: 18
                            implicitHeight: 18
                            icon: "x"
                            iconSize: 12
                            label: i18n("Remove")
                            onClicked: pane.alerts.history.close(card.where)
                        }
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: {
                            const summary = pane.alerts.plain(card.model.summary)
                            return !card.job || card.running || !summary ? summary : card.model.jobError ? i18n("%1 (failed)", summary) : i18n("%1 (finished)", summary)
                        }
                        visible: text
                        weight: Font.Medium
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: pane.alerts.plain(card.model.body)
                        visible: text
                        font.pixelSize: 13
                        color: Accent.dim
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        visible: card.running
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 6
                            radius: 3
                            color: Accent.veil(0.15)
                            Rectangle { width: Math.max(6, parent.width * (card.model.percentage ?? 0) / 100); height: 6; radius: 3; color: card.paused ? Accent.veil(0.6) : Accent.color }
                        }
                        RoundButton {
                            visible: card.model.suspendable ?? false
                            implicitWidth: 26; implicitHeight: 26; iconSize: 14
                            icon: card.paused ? "play" : "pause"
                            label: card.paused ? i18n("Continue") : i18n("Pause")
                            onClicked: card.paused ? pane.alerts.history.resumeJob(card.where) : pane.alerts.history.suspendJob(card.where)
                        }
                        RoundButton {
                            visible: card.model.killable ?? false
                            implicitWidth: 26; implicitHeight: 26; iconSize: 14
                            icon: "x"
                            label: i18n("Cancel")
                            onClicked: pane.alerts.history.killJob(card.where)
                        }
                    }
                    Txt {
                        visible: card.running
                        font.pixelSize: 12
                        color: Accent.dim
                        text: {
                            const parts = [(card.model.percentage ?? 0) + "%"]
                            const d = card.details
                            if (card.paused) parts.push(i18n("Paused"))
                            else if (d?.speed > 0) {
                                parts.push(i18n("%1/s", KCoreAddons.Format.formatByteSize(d.speed)))
                                if (d.totalBytes > d.processedBytes) {
                                    const s = Math.round((d.totalBytes - d.processedBytes) / d.speed)
                                    parts.push(s < 60 ? i18n("%1 s left", s) : i18n("%1 min left", Math.round(s / 60)))
                                }
                            }
                            return parts.join("  ·  ")
                        }
                    }

                    Flow {
                        visible: !card.job && (card.model.actionNames?.length ?? 0) > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 6
                        Repeater {
                            model: card.job ? [] : (card.model.actionNames ?? [])
                            Pill {
                                required property int index
                                required property string modelData
                                width: Math.min(implicitWidth, parent.width)
                                text: card.model.actionLabels[index]
                                onClicked: {
                                    pane.alerts.history.invokeAction(card.where, modelData, card.model.resident ? NM.Notifications.None : NM.Notifications.Close)
                                    pane.handled()
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: !card.job && (card.model.hasReplyAction ?? false)
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        implicitHeight: 32
                        radius: 16
                        color: Accent.veil(0.12)
                        TextInput {
                            id: reply
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: Accent.ink
                            selectionColor: Accent.color
                            selectedTextColor: Accent.text
                            font.family: "Outfit"
                            font.pixelSize: 13
                            onAccepted: if (text) pane.alerts.history.reply(card.where, text, card.model.resident ? NM.Notifications.None : NM.Notifications.Close)
                            Txt {
                                anchors.fill: parent
                                visible: !reply.text
                                text: card.model.replyPlaceholderText || card.model.replyActionLabel || i18n("Reply, then press Enter")
                                font.pixelSize: 13
                                color: Accent.veil(0.6)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
