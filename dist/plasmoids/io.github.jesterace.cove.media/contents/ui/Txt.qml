import QtQuick
import "../../../io.github.jesterace.cove.dock/contents/accent"

Text {
    property int weight: Font.Normal
    color: Accent.ink
    font.family: "Outfit"
    font.pixelSize: 14
    font.weight: weight
    font.features: ({ "tnum": 1 })
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
