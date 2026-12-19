import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Catalog.js" as Catalog

Scope {
    id: store
    readonly property string directory: (Quickshell.env("XDG_STATE_HOME") ||
        Quickshell.env("HOME") + "/.local/state") + "/pitwall"
    property var state: Catalog.readState(null)
    property bool initialized: false
    property string notice: ""

    function save() {
        Qt.callLater(store.flush);
    }
    function flush() {
        if (initialized && !notice)
            file.setText(JSON.stringify(state) + "\n");
    }

    Process {
        command: ["mkdir", "-p", "--", store.directory]
        running: true
        onExited: code => {
            if (code === 0) {
                file.path = store.directory + "/usage.json";
            } else {
                store.notice = "Session only · no storage";
                store.initialized = true;
            }
        }
    }
    FileView {
        id: file
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (store.initialized) return;
            try {
                store.state = Catalog.readState(text());
            } catch (e) {
                store.notice = "Invalid usage.json · session only";
            }
            store.initialized = true;
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                store.notice = "Cannot read usage.json";
            store.initialized = true;
        }
        onSaveFailed: store.notice = "Session only · save failed"
    }
}
