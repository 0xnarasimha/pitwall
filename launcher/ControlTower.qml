pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../engine"

DraftFrame {
    id: tower
    required property BrowseModel controller
    required property bool compact
    property string notice: ""
    readonly property int total: controller.actionMode ? controller.actions.length : controller.results.length
    readonly property int position: controller.actionMode ? controller.actionIndex : controller.index
    readonly property bool inputFocused: search.activeFocus
    readonly property var displayed: !controller.actionMode ? [] :
        compact ? controller.list.slice(controller.current, controller.current+1) : controller.visibleRows
    width: compact ? 180 : 272
    height: controller.actionMode ? (compact ? 116 : 240) : (compact ? 90 : 110)
    ink: "#d8d8d8"
    notch: 15
    weight: 2
    border.color: "#8a8a8a"
    function focusInput() { search.forceActiveFocus(); }
    MouseArea { anchors.fill: parent }
    Rectangle { x: parent.width-1; y: parent.height/2-1; height: 2; width: 15; color: "#d8d8d8" }
    Rectangle { x: parent.width-2; y: parent.height/2-6; height: 12; width: 3; color: "#d8d8d8" }
    Column {
        anchors.fill: parent
        anchors.margins: tower.compact ? 8 : 12
        Item {
            width: parent.width
            height: 22
            Ink {
                text: tower.controller.actionMode ? "ACTIONS" : tower.compact ? "TIMING" : "TIMING TOWER"
                font.letterSpacing: 1.8
                font.weight: Font.DemiBold
            }
            Ink {
                anchors.right: parent.right
                text: (tower.total ? tower.position+1 : 0) + " / " + tower.total
                color: "#a6a6a6"
            }
            Rectangle { y: parent.height-1; width: parent.width; height: 1; color: "#454545" }
        }
        Item {
            width: parent.width
            height: tower.compact ? 30 : 38
            Item {
                y: parent.height/2 - 19
                visible: !tower.controller.actionMode
                Rectangle { x: 4; y: 10; width: 13; height: 13; radius: 7; color: "transparent"; border.color: "#cccccc"; border.width: 2 }
                Rule { x: 15; y: 20; endX: 21; endY: 26; height: 2; color: "#cccccc" }
            }
            SearchInput {
                id: search
                x: 31
                width: parent.width-35
                height: parent.height
                controller: tower.controller
                compact: tower.compact
            }
            Ink {
                visible: tower.controller.actionMode
                width: parent.width
                height: parent.height
                text: tower.controller.selected?.name ?? ""
                font.pixelSize: 17
                elide: Text.ElideRight
            }
        }
        Item {
            visible: tower.controller.actionMode
            width: parent.width
            height: !visible ? 0 : tower.compact ? 26 : 130
            Ink {
                visible: !tower.total
                height: parent.height
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tower.controller.actionMode ? "No additional actions" : "No applications found"
                font.pixelSize: tower.compact ? 11 : 14
            }
            Repeater {
                model: tower.displayed
                delegate: ApplicationRow {
                    required property int index
                    required property var modelData
                    width: parent.width
                    y: 26 * index
                    entry: modelData
                    action: tower.controller.actionMode
                    ordinal: (tower.compact ? tower.controller.current : tower.controller.start + index) + 1
                    selected: tower.compact || ordinal - 1 === tower.controller.current
                    onChosen: id => {
                        if (action) tower.controller.activate(tower.controller.selectedId, id);
                        else tower.controller.activate(id);
                    }
                }
            }
        }
        Item {
            width: parent.width
            height: 26
            Rectangle { width: parent.width; height: 1; color: "#454545" }
            Ink {
                y: tower.compact ? 4 : 9
                width: parent.width
                elide: Text.ElideRight
                text: tower.controller.error || tower.notice || (tower.controller.actionMode ? "TAB  BACK" :
                      !tower.total ? "No applications found" : tower.compact ? "CTRL+0  RESET" :
                      "CAR  " + (tower.controller.selected?.number ?? "—"))
                color: "#a6a6a6"
            }
            Ink {
                visible: !tower.compact && !tower.controller.error && !tower.notice && tower.total > 0
                anchors.right: parent.right
                y: 9
                color: "#a6a6a6"
                text: tower.controller.actionMode ? "ENTER  RUN" :
                      tower.controller.following ? "CTRL+0  RESET" : "GRID  " + tower.controller.pageRows.length + " / 12"
            }
        }
    }
}
