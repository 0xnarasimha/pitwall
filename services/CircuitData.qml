import QtQuick
import Quickshell
import Quickshell.Io

// Shared by all outputs. Opening the launcher never re-reads the circuit.
Scope {
    id: root
    readonly property string base: Quickshell.shellDir + "/assets/circuits/interlagos/"
    property var points: []
    property var annotations: []
    property bool failed: false

    function loadFile(raw: string, geometry: bool) {
        try {
            const value = JSON.parse(raw);
            if (geometry) {
                if (value.version !== 1 || !Array.isArray(value.points) || value.points.length !== 2048)
                    throw new Error("invalid Interlagos samples");
                root.points = value.points;
            } else {
                if (!Array.isArray(value) || !value.length)
                    throw new Error("invalid circuit annotations");
                root.annotations = value;
            }
        } catch (error) {
            console.warn("Circuit:", error);
            root.failed = true;
        }
    }

    FileView {
        path: root.base + "centerline.json"
        preload: true
        onLoaded: root.loadFile(text(), true)
        onLoadFailed: root.failed = true
    }

    FileView {
        path: root.base + "annotations.json"
        preload: true
        onLoaded: root.loadFile(text(), false)
        onLoadFailed: root.failed = true
    }
}
