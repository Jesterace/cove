import QtQuick

// A small bar in the colors of a style: the clock label, with the accent color next to it.
Rectangle {
    id: sample
    property var look
    component Paint: Gradient {
        id: paint
        property var part
        orientation: ["horizontal", "diagonal", "crossdiagonal"].includes(part?.kind) ? Gradient.Horizontal : Gradient.Vertical
        GradientStop { position: 0; color: paint.part?.a ?? "transparent" }
        GradientStop { position: 1; color: paint.part?.b ?? "transparent" }
    }
    implicitWidth: 104
    implicitHeight: 30
    radius: 15
    border.width: 1
    border.color: look?.bar.edge ?? "#40808080"
    gradient: Paint { part: sample.look?.bar }
    Rectangle {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 5 }
        height: 20
        radius: 10
        gradient: Paint { part: sample.look?.clock }
        Row {
            anchors.centerIn: parent
            spacing: 5
            Rectangle { width: 18; height: 6; radius: 3; color: sample.look?.pillAccent ?? "transparent" }
            Repeater {
                model: 3
                Rectangle { width: 6; height: 6; radius: 3; color: sample.look?.pillInk ?? "transparent"; opacity: 0.6 }
            }
        }
    }
}
