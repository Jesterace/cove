import QtQuick
import QtQuick.Shapes
import "../../../io.github.jesterace.cove.dock/contents/accent"

Column {
    id: ring
    property string label
    property real percent: -1
    spacing: 8
    Accessible.role: Accessible.StaticText
    Accessible.name: label + " " + value.text

    Item {
        width: 58
        height: 58
        anchors.horizontalCenter: parent.horizontalCenter

        component Arc: ShapePath {
            property real sweep
            fillColor: "transparent"
            strokeWidth: 6
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 29; centerY: 29; radiusX: 26; radiusY: 26; startAngle: -90; sweepAngle: sweep }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            Arc { strokeColor: Accent.veil(0.14); sweep: 360 }
            Arc {
                strokeColor: ring.percent > 0 ? Accent.color : "transparent"
                sweep: 3.6 * Math.max(0, Math.min(100, ring.percent))
                Behavior on sweep { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }
        }
        Txt {
            id: value
            anchors.centerIn: parent
            text: ring.percent < 0 ? "–" : Math.round(ring.percent) + "%"
            font.pixelSize: 13
            weight: Font.DemiBold
        }
    }
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        text: ring.label
        font.pixelSize: 13
        color: Accent.dim
    }
}
