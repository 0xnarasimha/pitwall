pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../engine/Battery.js" as Battery

// Left-side battery instrument under the map key. `monitor` is duck-typed
// ({percent, status, blockCount, totalBlocks}) so tests can drive it with a
// plain object; production passes BatteryMonitor.
DraftFrame {
    id: plate
    required property var monitor
    width: 292
    height: 76
    ink: "#a6a6a6"
    notch: 10
    weight: 1
    border.color: "#555"
    MouseArea { anchors.fill: parent }

    Ink { x: 12; y: 9; text: "BATTERY"; font.letterSpacing: 1.5; color: "#cccccc" }
    Ink {
        id: percentText
        objectName: "batteryPercent"
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 7
        text: Battery.formatPercent(plate.monitor.percent)
        font.pixelSize: 15
        font.bold: true
        color: "#d8d8d8"
    }
    Rectangle { x: 12; y: 30; width: parent.width - 24; height: 1; color: "#454545" }
    Item {
        id: bar
        objectName: "batteryBar"
        readonly property int filled: plate.monitor.blockCount ?? 0
        x: 12
        y: 40
        width: parent.width - 24
        height: 14
        Repeater {
            model: plate.monitor.totalBlocks ?? 12
            Rectangle {
                required property int index
                x: index * 22
                width: 18
                height: 14
                color: index < bar.filled ? "#d8d8d8" : "#141414"
                border.color: "#555"
                border.width: 1
            }
        }
    }
    Ink {
        objectName: "batteryStatus"
        x: 12
        y: 60
        text: plate.monitor.status ?? "NO BATTERY"
        color: "#8a8a8a"
        font.letterSpacing: 1.2
    }
}
