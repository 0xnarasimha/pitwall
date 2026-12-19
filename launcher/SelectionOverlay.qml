import QtQuick
import "../components"
import "../engine/GridLayout.js" as Layout

Item {
    id: leader
    required property var car
    required property var cars
    required property var labels
    required property bool compact
    property bool showWorkspace: false
    readonly property point tick: Qt.point(compact ? 890 : 936,540)
    readonly property bool direct: Layout.connected(tick,car,cars,labels,showWorkspace)
    readonly property real direction: Math.atan2((car?.y ?? 540)-540, (car?.x ?? tick.x)-tick.x)
    readonly property rect callout: Qt.rect(tick.x+26,530,34,20)
    visible: !!car && (direct || !Layout.obscured(callout, cars))
    Rule {
        x: leader.tick.x
        y: leader.tick.y
        endX: leader.direct ? leader.car.x - 21*Math.cos(leader.direction) : leader.callout.x
        endY: leader.direct ? leader.car.y - 18*Math.sin(leader.direction) : y
        color: "#dedede"
    }
    Rectangle {
        visible: !leader.direct
        x: leader.callout.x
        y: leader.callout.y
        width: leader.callout.width
        height: leader.callout.height
        color: "#d90b0b0b"
        border.color: "#cccccc"
        Ink { anchors.centerIn: parent; text: leader.car?.number ?? ""; font.bold: true; color: "#d8d8d8" }
    }
}
