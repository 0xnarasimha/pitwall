import QtQuick
import "../components"
import "../engine"

TextInput {
    id: input
    required property BrowseModel controller
    required property bool compact
    objectName: "query"
    text: controller.query
    onTextEdited: controller.setQuery(text)
    color: "#d8d8d8"
    selectionColor: "#dedede"
    selectedTextColor: "#050505"
    font.family: "IBM Plex Mono"
    font.pixelSize: compact ? 17 : 22
    verticalAlignment: TextInput.AlignVCenter
    clip: true
    focus: true
    selectByMouse: true
    readOnly: controller.actionMode
    opacity: controller.actionMode ? 0 : 1
    maximumLength: 512
    Ink {
        x: 6
        height: parent.height
        text: "Search"
        visible: !input.text && !input.preeditText
        font.pixelSize: input.font.pixelSize
        color: "#858585"
    }

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        const c = input.controller;
        const k = event.key;
        const ctrl = event.modifiers & Qt.ControlModifier;
        const alt = event.modifiers & Qt.AltModifier;
        if (input.inputMethodComposing && k !== Qt.Key_Escape) return;
        if (c.lyricMode) {
            if (k === Qt.Key_Escape)
                c.closeLyrics();
            else if (k === Qt.Key_Space && !event.isAutoRepeat)
                c.lyricToggle();
            else if (k === Qt.Key_Right)
                c.lyricSeek(5);
            else if (k === Qt.Key_Left)
                c.lyricSeek(-5);
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Escape)
            c.close();
        else if (event.modifiers === Qt.ShiftModifier && !input.text && !c.actionMode &&
                 k === Qt.Key_Right) {
            if (!event.isAutoRepeat)
                c.stationRequested("settings");
        }
        else if (k === Qt.Key_Up || k === Qt.Key_Down)
            c.move(k === Qt.Key_Up ? -1 : 1);
        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
            c.move(k === Qt.Key_PageUp ? -12 : 12);
        else if (k === Qt.Key_Enter || k === Qt.Key_Return) {
            if (!event.isAutoRepeat) c.activateSelected();
        } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            if (!event.isAutoRepeat) c.toggleActions();
        } else if (ctrl && k === Qt.Key_P) {
            if (!event.isAutoRepeat) c.pin();
        } else if (ctrl && k === Qt.Key_0) {
            c.home();
        } else if (alt && k >= Qt.Key_1 && k <= Qt.Key_8) {
            if (!event.isAutoRepeat && !c.actionMode)
                c.activate(c.pageRows[k-Qt.Key_1]?.id);
        } else return;
        event.accepted = true;
    }
}
