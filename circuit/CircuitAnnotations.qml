pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../config"
import "../engine/GridLayout.js" as Layout

// Home positions are surveyed on the final texture. Only anchors rotate.
Item {
    id: root
    property Theme theme: Theme {}
    required property var labels
    required property var cars

    Repeater {
        model: root.labels.length

        delegate: Item {
            id: label
            required property int index
            readonly property var dataRow: root.labels[index]
            visible: !!dataRow && !Layout.obscured(dataRow.box, root.cars)
            readonly property bool turn: dataRow?.priority === 3
            readonly property bool toLeft: dx < 0
            readonly property real dx: dataRow?.dx ?? 1
            readonly property real dy: dataRow?.dy ?? 0
            readonly property real distance: Math.hypot(dx, dy)
            x: dataRow?.anchor.x ?? 0
            y: dataRow?.anchor.y ?? 0
            Rule {
                x: 16 * label.dx / label.distance
                y: 16 * label.dy / label.distance
                endX: label.dx
                endY: label.dy
                color: root.theme.structure
            }
            Rectangle {
                x: label.dx - (label.toLeft ? 12 : 0)
                y: label.dy
                width: 12
                height: 1
                color: root.theme.asphalt
            }
            Column {
                x: Math.round(label.dx + (label.toLeft ? -16 - width : 16))
                y: Math.round(label.dy - 9)
                Ink {
                    visible: label.turn
                    width: Math.max(implicitWidth, name.implicitWidth)
                    text: label.dataRow?.id ?? ""
                    horizontalAlignment: label.toLeft ? Text.AlignRight : Text.AlignLeft
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1
                    style: Text.Outline
                    styleColor: root.theme.paper
                }
                Ink {
                    id: name
                    visible: text.length > 0
                    text: label.dataRow?.text ?? ""
                    color: label.turn ? root.theme.selected : root.theme.secondaryInk
                    font.letterSpacing: .85
                    style: Text.Outline
                    styleColor: root.theme.paper
                }
            }
        }
    }
}
