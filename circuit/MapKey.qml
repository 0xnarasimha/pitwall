import QtQuick
import "../components"

// Sheet lettering and scale are screen-space; north is +X in the site frame.
Item {
    id: key
    required property real zoom
    required property real angle
    width: 292
    height: 199

    Ink { text: "CIRCUIT PLAN   /   BR–01"; font.letterSpacing: 1.55; color: "#858585" }
    Ink { y: 24; text: "INTERLAGOS"; font.pixelSize: 35; font.weight: Font.Medium; font.letterSpacing: 1.6 }
    Ink { y: 76; text: "AUTÓDROMO JOSÉ CARLOS PACE"; font.pixelSize: 12; font.letterSpacing: 1; color: "#a6a6a6" }
    Rectangle { y: 105; width: parent.width; height: 1; color: "#454545" }
    Ink { y: 116; text: "4.309 KM   /   15 TURNS   /   CCW"; color: "#a6a6a6"; font.letterSpacing: .55 }

    Item {
        y: 166
        width: key.zoom * 100
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: parent.width / 4
                x: index * width
                height: 5
                color: index % 2 ? "#050505" : "#a6a6a6"
                border.color: "#a6a6a6"
            }
        }
        Ink { y: 9; text: "0"; color: "#858585" }
        Ink { y: 9; x: parent.width / 2 - width/2; text: "50"; color: "#858585" }
        Ink { y: 9; x: parent.width - width/2; text: "100 m"; color: "#858585" }
    }
    Item {
        x: 237
        y: 171
        rotation: key.angle
        Rectangle { x: -18; y: -18; width: 36; height: 36; radius: 18; color: "transparent"; border.color: "#555" }
        Rectangle { x: -22; width: 44; height: 1; color: "#8a8a8a" }
        Rectangle { y: -22; width: 1; height: 44; color: "#555" }
        Rule { x: -7; y: -5; endX: 22; endY: 0; color: "#cccccc" }
        Rule { x: -7; y: 5; endX: 22; endY: 0; color: "#cccccc" }
        Rule { x: -7; y: -5; endX: 0; endY: 0; color: "#cccccc" }
        Rule { x: -7; y: 5; endX: 0; endY: 0; color: "#cccccc" }
        Ink { x: 28; y: -8; rotation: -key.angle; text: "N" }
    }
}
