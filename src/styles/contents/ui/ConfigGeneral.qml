import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

KCM.SimpleKCM {
    id: page
    property string cfg_hidden
    property alias cfg_authors: authors.checked
    readonly property var hidden: cfg_hidden.split("\n").filter(path => path)
    property var styles: []

    Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: ["python3 '" + decodeURIComponent(String(Qt.resolvedUrl("../scripts/bbstyle.py")).replace("file://", "")).replace(/'/g, "'\\''") + "' list"]
        onNewData: (source, result) => {
            disconnectSource(source)
            if (result["exit code"] === 0) page.styles = JSON.parse(result["stdout"]).styles
        }
    }

    Kirigami.FormLayout {
        ColumnLayout {
            Kirigami.FormData.label: i18n("Styles in the menu:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            Repeater {
                model: page.styles
                QQC2.CheckBox {
                    required property var modelData
                    text: modelData.name
                    checked: !page.hidden.includes(modelData.path)
                    onToggled: page.cfg_hidden = (checked ? page.hidden.filter(path => path !== modelData.path) : [...page.hidden, modelData.path]).join("\n")
                }
            }
        }
        QQC2.CheckBox {
            id: authors
            Kirigami.FormData.label: i18n("Below the name:")
            text: i18n("Show who made the style")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            text: i18n("The style in use always stays in the menu. Transparency, window title bars and app colors are in the menu too, while a style is on.")
        }
    }
}
