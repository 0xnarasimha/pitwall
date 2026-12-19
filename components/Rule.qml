import QtQuick

Rectangle {
    required property real endX
    required property real endY
    width: Math.hypot(endX - x, endY - y)
    height: 1
    color: "#555555"
    transformOrigin: Item.Left
    rotation: Math.atan2(endY - y, endX - x) * 180 / Math.PI
    antialiasing: true
}
