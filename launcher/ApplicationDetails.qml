pragma ComponentBehavior: Bound
import QtQuick
import "../components"

DraftFrame {
    id: plate
    required property var entry
    width: 320
    height: 228
    MouseArea { anchors.fill: parent }
    Ink {
        x: 15; y: 10
        text: plate.entry?.driver?.toUpperCase() ?? "SELECTED ENTRY"
        font.letterSpacing: 1.25; color: "#cccccc"
    }
    Ink {
        anchors.right: parent.right
        anchors.rightMargin: 15
        y: 10
        text: plate.entry?.running ? "RUNNING  ■" : "RUNNING  —"
        color: "#a6a6a6"
    }
    Ink { x: 15; y: 32; text: plate.entry?.number ?? "—"; font.pixelSize: 23; font.bold: true; color: "#d8d8d8" }
    Ink {
        x: 99
        y: 32
        width: 206
        text: plate.entry?.name ?? "No selection"
        elide: Text.ElideRight
        font.pixelSize: 23
        font.weight: Font.Medium
    }
    AppMark {
        x: 65; y: 32
        width: 26; height: 26
        visible: !!plate.entry
        source: plate.entry?.iconUrl ?? ""
        fallback: plate.entry?.name ?? ""
    }
    Rectangle { x: 15; y: 68; width: 290; height: 1; color: "#454545" }
    Rectangle { x: 23; y: 125; width: 274; height: 1; color: "#555" }
    Repeater {
        model: [67,95,208,253]
        Rectangle {
            required property int modelData
            x: modelData
            y: 78
            height: 93
            width: 1
            color: "#454545"
        }
    }
    Rectangle { x: 67; y: 84; width: 186; height: 1; color: "#454545" }
    Rectangle { x: 67; y: 165; width: 186; height: 1; color: "#454545" }
    Image {
        x: 67
        y: 85
        width: 186
        height: 80
        source: Qt.resolvedUrl("../assets/cars/detail.svg")
        sourceSize: Qt.size(760,328)
        smooth: true
        mipmap: true
        opacity: plate.entry ? 1 : .25
    }
    Ink { x: 24; y: 102; text: "R"; color: "#8a8a8a" }
    Ink { x: 287; y: 102; text: "F"; color: "#8a8a8a" }
    Rule { x: 285; y: 121; endX: 293; endY: 125; color: "#a6a6a6" }
    Rule { x: 285; y: 129; endX: 293; endY: 125; color: "#a6a6a6" }
    Rectangle { x: 15; y: 182; width: 290; height: 1; color: "#454545" }
    Ink {
        x: 15
        y: 195
        width: 182
        text: plate.entry?.genericName || plate.entry?.id || "—"
        font.pixelSize: 13
        elide: Text.ElideRight
    }
    Ink { x: 209; y: 196; text: plate.entry?.actions.length ? "TAB  ACTIONS" : ""; color: "#a6a6a6" }
}
