import QtQuick
import "../components"

Rectangle {
    id: row
    required property var entry
    required property bool selected
    required property bool action
    required property int ordinal
    signal chosen(string id)
    height: 26
    color: selected ? "#f6f6f6" : hit.containsMouse ? "#282828" : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }
    Ink {
        x: 6
        width: 30
        height: parent.height
        text: row.action ? String(row.ordinal).padStart(2, "0") : row.entry.number
        font.pixelSize: text.length > 2 ? 12 : 15
        font.weight: Font.DemiBold
        color: row.selected ? "#050505" : "#a6a6a6"
    }
    Rectangle { x: 37; y: 6; height: 14; width: 1; color: row.selected ? "#8a8a8a" : "#454545" }
    Ink {
        x: 46
        width: parent.width - 83
        height: parent.height
        text: row.entry.name
        elide: Text.ElideRight
        font.pixelSize: 16
        font.weight: row.selected ? Font.DemiBold : Font.Normal
        color: row.selected ? "#050505" : "#cccccc"
    }
    Rectangle {
        visible: !row.action && !!row.entry.running
        x: parent.width - 31
        y: 11
        width: 4
        height: 4
        color: row.selected ? "#050505" : "#d8d8d8"
    }
    Ink {
        anchors.right: parent.right
        anchors.rightMargin: 7
        height: parent.height
        text: !row.action && row.entry.pinned ? "◆" : row.selected ? "›" : ""
        font.pixelSize: text === "›" ? 20 : 12
        color: row.selected ? "#050505" : "#cccccc"
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property string pressedId: ""
        onPressed: pressedId = row.entry.id
        onClicked: {
            if (pressedId === row.entry.id) row.chosen(pressedId);
        }
    }
}
