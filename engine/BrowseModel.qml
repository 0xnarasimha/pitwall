import QtQuick
import "Selection.js" as Selection
import "Search.js" as Search

QtObject {
    id: root
    required property var rows
    required property var dispatch
    property bool opened: false
    property bool busy: false
    property string query: ""
    property string error: ""
    property string selectedId: ""
    property var results: []
    property bool actionMode: false
    property int actionIndex: 0
    property bool inspectMode: false
    property bool following: false
    property bool lyricMode: false
    readonly property int index: Selection.indexForId(results, selectedId)
    readonly property var selected: index < 0 ? null : results[index]
    readonly property int page: Selection.pageForIndex(index, 12)
    readonly property var pageRows: results.slice(page*12, page*12+12)
    readonly property var actions: selected?.actions ?? []
    readonly property var list: actionMode ? actions : pageRows
    readonly property int current: actionMode ? actionIndex : index - page*12
    readonly property int start: Selection.windowStart(current, list.length, 5, current - 3)
    readonly property var visibleRows: list.slice(start, start+5)

    signal pinRequested(string appId)
    signal stationRequested(string view)
    signal lyricToggle()
    signal lyricSeek(real delta)
    signal navigation()
    signal rotate(int steps)
    signal home()
    onHome: following = false
    onRotate: {
        if (!actionMode) following = false;
    }

    onRowsChanged: {
        if (!opened)
            return;
        const before = selectedId;
        refresh(false);
        // A catalog change can replace the selection (app removed, or the
        // first rows arriving after open). Retarget the camera the same way
        // explicit navigation would, instead of aiming at the old car.
        if (!actionMode && selectedId !== before) {
            if (selectedId && following)
                navigation();
            else if (!selectedId)
                home();
        }
    }

    function refresh(reset: bool) {
        const previous = selectedId;
        const last = index;
        const oldAction = actions[actionIndex]?.id;
        const next = Search.rank(rows, query);
        const pos = reset ? 0 : Selection.selectAfterRefresh(next, previous, last);
        results = next;
        selectedId = next[pos]?.id ?? "";
        if (reset || selectedId !== previous)
            actionMode = false;
        actionIndex = actionMode ? Math.max(0, Selection.indexForId(actions, oldAction)) : 0;
    }

    function begin() {
        if (opened) return;
        refresh(true);
        opened = true;
    }

    function openLyrics() {
        if (opened) lyricMode = true;
    }
    function closeLyrics() {
        lyricMode = false;
    }

    function close() {
        opened = false;
        lyricMode = false;
        following = false;
        inspectMode = false;
        actionMode = false;
        actionIndex = 0;
        error = "";
        query = "";
        selectedId = "";
        results = [];
    }

    function setQuery(value: string) {
        if (!opened || actionMode || value === query) return;
        error = "";
        query = value;
        // Drop follow before refreshing: the refresh changes selection and
        // must not start a tracking pan toward the new default car.
        following = !!value.trim();
        refresh(true);
        if (following && selectedId) navigation();
        else home();
    }

    function move(delta: int) {
        if (!opened) return;
        error = "";
        if (actionMode) {
            actionIndex = Math.max(0, Selection.clampIndex(actions, actionIndex + delta));
            return;
        }
        const next = Selection.move(results, index, delta);
        if (next.id && (next.id !== selectedId || inspectMode || !following)) {
            selectedId = next.id;
            following = true;
            navigation();
        }
    }

    function toggleActions() {
        if (!selected) return;
        const leaving = actionMode;
        if (!leaving && (inspectMode || following))
            home();
        actionIndex = 0;
        error = "";
        actionMode = !leaving;
        if (leaving && query.trim() && selectedId) {
            following = true;
            navigation();
        }
    }

    function pin() {
        if (opened && selected && !actionMode)
            pinRequested(selectedId);
    }

    function activateSelected() {
        activate(selectedId, actionMode ? actions[actionIndex]?.id : "");
    }

    function activate(id, action = "") {
        if (!opened || busy || !id || Selection.indexForId(pageRows, id) < 0) return;
        if (actionMode ? (id !== selectedId || !action || Selection.indexForId(actions, action) < 0) : !!action)
            return;
        busy = true;
        try {
            if (dispatch(id, action))
                close();
            else
                error = "Entry unavailable";
        } catch (e) {
            error = "Launch failed";
            console.warn("PITWALL:", e);
        } finally {
            busy = false;
        }
    }
}
