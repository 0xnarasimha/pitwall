pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../config"
import "../engine"

Item {
    id: plate
    required property Theme theme
    required property Dimensions dimensions
    required property BrowseModel controller
    component SettingsLink: MouseArea {
        id: link
        width: 195
        height: 44
        x: parent.width - width - 28
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: plate.controller.stationRequested("settings")
        Accessible.role: Accessible.Button
        Accessible.name: "Settings"
        Accessible.onPressAction: plate.controller.stationRequested("settings")
        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            color: link.pressed ? plate.theme.terrain : link.containsMouse ? plate.theme.panelBg : "transparent"
        }
        Ink {
            x: parent.width-width-9
            y: 22 - baselineOffset
            text: "→"
            color: plate.theme.primary
            font.pixelSize: 17
        }
        Ink {
            x: parent.width-width-34
            y: 22 - baselineOffset
            text: "SETTINGS"
            font.letterSpacing: 1.5
            font.weight: Font.DemiBold
            font.pixelSize: 12
            color: link.containsMouse ? plate.theme.selected : plate.theme.secondaryInk
        }
        Ink {
            x: 17
            y: 22 - baselineOffset
            visible: !plate.controller.query && !plate.controller.actionMode
            text: "SHIFT →"
            color: plate.theme.secondaryInk
        }
    }
    Rectangle {
        width: parent.width
        height: 44
        color: plate.theme.barBg
        MouseArea { anchors.fill: parent }
        Repeater {
            model: 3
            Rectangle {
                required property int index
                x: 36 + 8*index
                y: 16
                width: 4
                height: 15
                rotation: 25
                color: ["#fff", "#aaa", "#666"][index]
            }
        }
        Ink { x: 76; y: 15; text: "BR / INTERLAGOS"; font.letterSpacing: 1.55; font.pixelSize: 12; color: plate.theme.primary }
        Ink {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 11
            text: "PITWALL"
            font.pixelSize: plate.theme.titleSize
            font.letterSpacing: 6
            font.bold: true
            color: plate.theme.selected
        }
        Ink {
            anchors.right: parent.right
            anchors.rightMargin: 37
            y: 15
            text: plate.controller.pageRows.length + " ON TRACK   /   " + plate.controller.rows.length + " APPLICATIONS"
            font.letterSpacing: 1.25
            font.pixelSize: 12
            color: plate.theme.primary
        }
    }
    Rectangle {
        width: parent.width
        y: 1032
        height: 48
        color: plate.theme.barBg
        MouseArea { anchors.fill: parent }
        SettingsLink {}
        Ink {
            anchors.horizontalCenter: parent.horizontalCenter
            y: plate.dimensions.footerBaselineY - parent.y - baselineOffset
            text: plate.controller.actionMode ? "↑↓ Select     Enter Run action     Tab Back     Esc Close" :
                  "↑↓ Select     Enter Launch     Tab Actions     Ctrl+P " + (plate.controller.selected?.pinned ? "Unpin" : "Pin") +
                  (plate.controller.inspectMode || plate.controller.following ? "     Ctrl+0 Reset" : "     Ctrl+Wheel Inspect") + "     Esc Close"
            font.pixelSize: plate.theme.instrumentSize
            color: plate.theme.secondaryInk
        }
    }
    Repeater {
        model: [44,1031]
        delegate: Rectangle {
            id: edge
            required property int modelData
            x: 32
            y: modelData
            width: 1856
            height: 1
            color: plate.theme.structure
            Repeater {
                model: 59
                Rectangle {
                    required property int index
                    width: 1
                    height: index % 5 ? 3 : 7
                    x: index * 32
                    y: edge.y === 44 ? 0 : -height
                    color: index % 5 ? plate.theme.structure : plate.theme.asphalt
                }
            }
        }
    }
}
