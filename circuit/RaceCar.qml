import QtQuick
import "../components"

Item {
    id: car
    required property var pose
    readonly property bool selected: !!pose?.selected
    readonly property var tag: pose?.tag
    readonly property real magnification: pose?.scale ?? 1
    readonly property bool detailed: magnification > 2.7
    visible: !!pose
    x: pose?.x ?? 0
    y: pose?.y ?? 0
    z: selected ? 2 : 1

    DraftFrame {
        visible: car.selected
        x: -width/2
        y: -height/2
        width: 40*car.magnification
        height: width - 8
        border.width: 0
        color: "transparent"
        ink: "#d8d8d8"
        notch: car.detailed ? 20 : 9
        weight: 2
    }
    Rule {
        visible: !!car.tag
        readonly property real fraction: Math.min(1,15*car.magnification / Math.max(1,Math.hypot(endX,endY)))
        x: endX * fraction
        y: endY * fraction
        endX: badge.x + badge.width/2
        endY: badge.y + badge.height/2
        color: car.selected ? "#fff" : "#999"
    }
    Image {
        id: sprite
        objectName: "sprite"
        x: -16
        y: -7
        width: 32
        height: 14
        source: Qt.resolvedUrl(car.detailed ? "../assets/cars/detail.svg" : "../assets/cars/sprite.svg")
        sourceSize: car.detailed ? Qt.size(760,328) : Qt.size(128,56)
        rotation: car.pose?.heading ?? 0
        scale: car.magnification
        opacity: car.selected ? 1 : .65
        Behavior on opacity { NumberAnimation { duration: 120 } }
        mipmap: true
        smooth: true
    }
    // The engine cover is large enough to carry the actual app emblem in
    // follow mode. Keep it upright while the chassis turns underneath it.
    AppMark {
        visible: car.detailed
        width: car.detailed ? 4.8*car.magnification : 0
        height: width
        x: -width/2 - 5*car.magnification*Math.cos(sprite.rotation*Math.PI/180)
        y: -height/2 - 5*car.magnification*Math.sin(sprite.rotation*Math.PI/180)
        source: car.detailed ? car.pose.iconUrl : ""
        fallback: car.pose?.appName ?? ""
    }
    Rectangle {
        id: badge
        visible: !!car.tag
        x: car.tag ? car.tag.x - car.x : 0
        y: car.tag ? car.tag.y - car.y : 0
        width: car.tag?.width ?? 0
        height: car.tag?.height ?? 0
        color: car.selected ? "#fff" : "#101010"
        border.color: car.selected ? "#fff" : "#999"
        Rectangle {
            width: Math.max(0,parent.height-2)
            height: width
            x: 1; y: 1
            color: "#111"
            AppMark {
                objectName: "logo"
                anchors.centerIn: parent
                width: Math.max(0,parent.width-4)
                height: width
                source: car.pose?.iconUrl ?? ""
                fallback: car.pose?.appName ?? ""
            }
        }
        Ink {
            id: number
            objectName: "number"
            x: parent.height + 6
            anchors.verticalCenter: parent.verticalCenter
            text: car.pose?.number ?? ""
            font.pixelSize: car.detailed ? 17 : car.selected ? 13 : 11
            font.bold: true
            color: car.selected ? "#050505" : "#dedede"
        }
        Ink {
            objectName: "driver"
            anchors.left: number.right
            anchors.leftMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            text: car.tag?.name ?? ""
            font.pixelSize: number.font.pixelSize
            font.weight: Font.Medium
            color: car.selected ? "#050505" : "#cccccc"
        }
    }
}
