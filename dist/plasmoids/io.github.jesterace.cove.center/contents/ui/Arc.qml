import QtQuick
import QtQuick.Shapes
import "../../../io.github.jesterace.cove.dock/contents/accent"

// Small progress ring for the pill.
Item {
    id: arc
    property real percent: 0
    width: 18
    height: 18
    component Line: ShapePath {
        property real sweep
        fillColor: "transparent"
        strokeWidth: 3
        capStyle: ShapePath.RoundCap
        PathAngleArc { centerX: 9; centerY: 9; radiusX: 7; radiusY: 7; startAngle: -90; sweepAngle: sweep }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Line { strokeColor: Accent.pillVeil(0.25); sweep: 360 }
        Line { strokeColor: Accent.pillColor; sweep: 3.6 * Math.max(2, Math.min(100, arc.percent)) }
    }
}
