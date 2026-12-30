import QtQuick
import org.kde.notificationmanager as NM
import org.kde.plasma.clock as PlasmaClock

// Plasma's notifications. Takes over from the system tray's notification widget:
// Do Not Disturb, timeouts, sounds and history all follow the same settings.
Item {
    id: alerts

    property bool hold: false // while true, the current notification stays
    readonly property var current: shown.count > 0 ? shown.objectAt(0) : null
    readonly property alias history: past
    readonly property int unread: past.unreadNotificationsCount
    readonly property alias jobs: running
    readonly property bool working: running.activeJobsCount > 0
    signal jobFinished(string summary, bool failed)

    readonly property bool inhibited: {
        clock.dateTime // re-check every minute
        if (!NM.Server.valid) return false
        const until = settings.notificationsInhibitedUntil
        return (until && !isNaN(until.getTime()) && Date.now() < until.getTime())
            || settings.notificationsInhibitedByApplication
            || (settings.inhibitNotificationsWhenFullscreen && settings.fullscreenFocused)
            || (settings.inhibitNotificationsWhenScreensMirrored && settings.screensMirrored)
    }
    onInhibitedChanged: NM.Server.inhibited = inhibited
    Component.onCompleted: NM.Server.inhibited = inhibited

    function plain(text) {
        return String(text || "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&(apos|#39);/g, "'").replace(/&amp;/g, "&").trim()
    }

    // Opening the list counts as seeing everything, also the ones that would stay in the pill.
    function markRead() {
        for (let i = shown.count - 1; i >= 0; --i) shown.objectAt(i)?.expire()
        past.lastRead = undefined
    }

    // Plasma's own clear() skips what never was a pop-up, such as finished downloads. Running ones cannot be closed, so they stay.
    function clear() {
        for (let i = past.count - 1; i >= 0; --i) past.close(past.index(i, 0))
        past.clear(NM.Notifications.ClearExpired)
    }

    PlasmaClock.Clock { id: clock }
    NM.Settings { id: settings; live: true }

    NM.Notifications {
        id: popups
        limit: 5
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false
        showJobs: false
        sortMode: NM.Notifications.SortByDate
        groupMode: NM.Notifications.GroupDisabled
        blacklistedDesktopEntries: settings.popupBlacklistedApplications
        blacklistedNotifyRcNames: settings.popupBlacklistedServices
        whitelistedDesktopEntries: alerts.inhibited ? settings.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: alerts.inhibited ? settings.doNotDisturbPopupWhitelistedServices : []
        urgencies: (!alerts.inhibited || settings.criticalPopupsInDoNotDisturbMode ? NM.Notifications.CriticalUrgency : 0)
            | (!alerts.inhibited ? NM.Notifications.NormalUrgency : 0)
            | (!alerts.inhibited && settings.lowPriorityPopups ? NM.Notifications.LowUrgency : 0)
    }

    Instantiator {
        id: shown
        model: popups
        delegate: QtObject {
            id: alert
            required property int index
            required property var model
            readonly property string notificationId: model.notificationId
            readonly property string summary: alerts.plain(model.summary) || model.applicationName
            readonly property string body: alerts.plain(model.body).replace(/\s+/g, " ")
            readonly property var icon: model.image || model.iconName || model.applicationIconName || "preferences-desktop-notification-bell"
            readonly property bool critical: model.urgency === NM.Notifications.CriticalUrgency
            // 0 means the sender wants it to stay.
            readonly property bool stays: critical || model.timeout === 0
            readonly property var timer: Timer {
                interval: alert.model.timeout > 0 ? alert.model.timeout : settings.popupTimeout
                running: !alert.stays && !alerts.hold
                onTriggered: alert.expire()
            }

            // The same rule as Plasma's own pop-ups: keep buttons usable in the list.
            function expire() {
                const buttons = model.hasDefaultAction || model.actionLabels?.length > 0 || model.configureActionLabel || model.hasReplyAction
                if (model.resident || (buttons && !model.transient)) model.expired = true
                else popups.expire(popups.index(index, 0))
            }

            onSummaryChanged: timer.restart()
            onBodyChanged: timer.restart()
            Component.onCompleted: {
                if (alerts.inhibited) model.wasAddedDuringInhibition = false
                if (model.desktopEntry && !model.notifyRcName) {
                    settings.registerKnownApplication(model.desktopEntry)
                    settings.save()
                }
                popups.stopTimeout(popups.index(index, 0))
            }
        }
        onObjectAdded: (index, object) => popups.playSoundHint(popups.index(index, 0))
        onObjectRemoved: (index, object) => popups.startTimeout(Number(object.notificationId))
    }

    NM.Notifications {
        id: past
        showExpired: true
        showDismissed: true
        showJobs: settings.jobsInNotifications
        sortMode: NM.Notifications.SortByTypeAndUrgency
        groupMode: NM.Notifications.GroupDisabled
        // Plasma leaves senders it does not know out of the history. Here they are listed too.
        blacklistedDesktopEntries: settings.historyBlacklistedApplications.filter(name => name !== "@other")
        blacklistedNotifyRcNames: settings.historyBlacklistedServices
        urgencies: NM.Notifications.CriticalUrgency | NM.Notifications.NormalUrgency | (settings.lowPriorityHistory ? NM.Notifications.LowUrgency : 0)
    }

    NM.Notifications {
        id: running
        showNotifications: false
        showJobs: true
        showExpired: true
        showDismissed: true
        groupMode: NM.Notifications.GroupDisabled
    }
    Instantiator {
        model: running
        delegate: QtObject {
            required property var model
            readonly property bool stopped: model.jobState === NM.Notifications.JobStateStopped
            onStoppedChanged: if (stopped) alerts.jobFinished(alerts.plain(model.summary), model.jobError !== 0)
        }
    }
}
