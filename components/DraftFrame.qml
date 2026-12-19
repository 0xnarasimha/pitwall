pragma ComponentBehavior: Bound
import QtQuick
import "../config"

Rectangle {
    id: frame
    property Theme theme: Theme {}
    property color ink: "#858585"
    property int notch: 10
    property int weight: 1
    // Translucent scheme tint: wallpaper shows faintly through plates
    // while borders and contents stay opaque.
    color: theme.panelBg
    border.color: "#454545"

    Repeater {
        model: 4
        Item {
            required property int index
            x: index % 2 ? frame.width : 0
            y: index > 1 ? frame.height : 0
            rotation: [0, 90, 270, 180][index]
            Rectangle { width: frame.notch; height: frame.weight; color: frame.ink }
            Rectangle { height: frame.notch; width: frame.weight; color: frame.ink }
        }
    }
}
