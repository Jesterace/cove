import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page
    property alias cfg_city: city.text
    property alias cfg_showDate: showDate.checked
    property alias cfg_showWeather: showWeather.checked
    property alias cfg_showMusic: showMusic.checked
    property alias cfg_showNext: showNext.checked
    property string cfg_calendars

    // One text field per link, plus an empty one to paste the next.
    ListModel { id: links }
    function joined() {
        const all = []
        for (let i = 0; i < links.count; ++i) {
            const link = tidy(links.get(i).link)
            if (link && !all.includes(link)) all.push(link)
        }
        return all.join(" ")
    }
    function tidy(text) { return text.replace(/\s+/g, "").replace(/^webcal:/i, "https:") }
    function fill() {
        if (links.count > 0 && joined() === cfg_calendars) return
        links.clear()
        for (const link of cfg_calendars.split(" ")) if (link) links.append({ link: link })
        links.append({ link: "" })
    }
    onCfg_calendarsChanged: fill()
    Component.onCompleted: fill()

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showDate; Kirigami.FormData.label: i18n("Show in the island:"); text: i18n("Date") }
        QQC2.CheckBox { id: showWeather; text: i18n("Weather") }
        QQC2.CheckBox { id: showMusic; text: i18n("Title of the music that is playing") }
        QQC2.CheckBox { id: showNext; text: i18n("Next event, from an hour before it starts") }

        QQC2.TextField {
            id: city
            Kirigami.FormData.label: i18n("Weather city:")
            placeholderText: i18n("Automatic")
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Google Calendar (view only)") }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            text: i18n("1. Open Google Calendar's settings.\n2. On the left, under \"Settings for my calendars\", click your calendar.\n3. Scroll down to \"Secret address in iCal format\" and copy it.\n4. Paste it here and click Apply.")
        }
        QQC2.Button {
            text: i18n("Open Google Calendar's settings")
            icon.name: "internet-web-browser"
            onClicked: Qt.openUrlExternally("https://calendar.google.com/calendar/r/settings")
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Calendar links:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            Repeater {
                model: links
                ColumnLayout {
                    id: entry
                    required property int index
                    required property string link
                    property string status
                    property bool good: false
                    property var request: null
                    spacing: Kirigami.Units.smallSpacing

                    function check() {
                        if (request) { request.onreadystatechange = () => {}; request.abort(); request = null }
                        const url = page.tidy(link)
                        good = false
                        if (!url) { status = ""; return }
                        if (!/^https:\/\/\S+\.ics(\?|$)/i.test(url)) { status = i18n("This is not the right link. It starts with https:// and ends with .ics."); return }
                        status = i18n("Checking…")
                        const r = request = new XMLHttpRequest()
                        r.onreadystatechange = () => {
                            if (r.readyState !== XMLHttpRequest.DONE || r !== entry.request) return
                            entry.request = null
                            entry.good = r.status === 200 && r.responseText.startsWith("BEGIN:VCALENDAR")
                            const name = (r.responseText.match(/^X-WR-CALNAME:(.*(?:\r?\n[ \t].*)*)/m)?.[1] ?? "").replace(/\r?\n[ \t]/g, "").replace(/\\(.)/g, "$1").trim()
                            entry.status = entry.good ? i18n("This link works: %1", name || i18n("calendar found"))
                                : r.status === 0 ? i18n("No connection, so the link could not be checked.")
                                : i18n("Google does not accept this link. Copy it again.")
                        }
                        r.open("GET", url)
                        r.send()
                    }
                    Component.onCompleted: check()
                    Component.onDestruction: if (request) { request.onreadystatechange = () => {}; request.abort() }
                    Timer { id: later; interval: 500; onTriggered: entry.check() }

                    RowLayout {
                        QQC2.TextField {
                            id: field
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
                            // The link works like a password, so it is only readable while you edit it.
                            echoMode: activeFocus ? TextInput.Normal : TextInput.Password
                            placeholderText: i18n("Paste a secret address here")
                            text: entry.link
                            onTextEdited: {
                                links.setProperty(entry.index, "link", text)
                                if (text && entry.index === links.count - 1) links.append({ link: "" })
                                page.cfg_calendars = page.joined()
                                later.restart()
                            }
                        }
                        QQC2.ToolButton {
                            visible: entry.link !== ""
                            icon.name: "edit-delete-remove"
                            text: i18n("Remove")
                            display: QQC2.AbstractButton.IconOnly
                            QQC2.ToolTip.text: text
                            QQC2.ToolTip.visible: hovered
                            onClicked: {
                                links.remove(entry.index)
                                page.cfg_calendars = page.joined()
                            }
                        }
                    }
                    QQC2.Label {
                        visible: text
                        text: entry.status
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            text: i18n("Anyone with a secret address can read that calendar, so don't share it. It stays on this computer. If it ever leaks, click Reset next to it in Google Calendar.")
        }
    }
}
