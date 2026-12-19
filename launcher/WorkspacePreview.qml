pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "../engine"
import "../engine/Workspace.js" as Workspace

// The previous launcher's live desktop, shrunk into the infield clearing
// above Reta Oposta. Only windows on the target monitor's current workspace
// are shown, at their real relative layout and stacking. Captures exist
// only while `active` (home overview, no zoom, no inspection): the binding
// below drops captureSource and `live` together, so nothing is copied
// while hidden, zoomed or in the offscreen review harness.
DraftFrame {
    id: preview
    required property BrowseModel controller
    required property bool active
    // HyprlandMonitor of the target screen, or null when unavailable.
    required property var monitor
    width: 304
    height: 192
    ink: "#a6a6a6"
    notch: 12
    weight: 1
    border.color: "#555"

    // A fresh QuickShell process starts with an empty Hyprland model:
    // no monitors/toplevels until refreshed over IPC. Refresh on becoming
    // visible, and hold the last workspace across transient nulls.
    property var heldWorkspace: null
    readonly property var effectiveMonitor: Workspace.effectiveMonitor(monitor, heldWorkspace)
    onActiveChanged: if (active && Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) {
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
    }
    Connections {
        target: preview.monitor
        enabled: !!preview.monitor
        function onActiveWorkspaceChanged() {
            if (preview.monitor && preview.monitor.activeWorkspace)
                preview.heldWorkspace = preview.monitor.activeWorkspace;
        }
    }
    readonly property var tiles: active ? Workspace.tiles(Hyprland.toplevels.values, effectiveMonitor) : []
    property int shownCount: 0
    readonly property bool anyShown: shownCount > 0
    readonly property var viewport: ({x: 10, y: 30, width: width - 20, height: height - 42})
    readonly property real fit: monitor && monitor.width > 0 && monitor.height > 0
        ? Math.min(viewport.width / monitor.width, viewport.height / monitor.height) : 0

    MouseArea { anchors.fill: parent }

    Ink {
        x: 10; y: 8
        text: "CURRENT WORKSPACE"
        font.letterSpacing: 1.4
        color: "#cccccc"
    }
    Ink {
        anchors.right: parent.right
        anchors.rightMargin: 10
        y: 8
        text: preview.tiles.length ? preview.tiles.length + (preview.tiles.length === 1 ? " WIN" : " WIN") : "—"
        color: "#8a8a8a"
    }
    Rectangle { x: 10; y: 26; width: parent.width - 20; height: 1; color: "#454545" }

    Ink {
        anchors.centerIn: parent
        y: 20
        visible: !preview.tiles.length
        text: "NO WINDOWS"
        color: "#666"
        font.letterSpacing: 1.4
    }

    Item {
        id: stage
        clip: true
        x: preview.viewport.x
        y: preview.viewport.y
        width: preview.viewport.width
        height: preview.viewport.height

        Repeater {
            model: preview.tiles
            delegate: Item {
                id: tileBox
                required property var modelData
                property bool shown: false
                onShownChanged: preview.shownCount = Math.max(0,
                    preview.shownCount + (shown ? 1 : -1))
                Component.onDestruction: if (shown)
                    preview.shownCount = Math.max(0, preview.shownCount - 1)
                x: preview.fit ? Math.round(modelData.x * preview.fit) : 0
                y: preview.fit ? Math.round(modelData.y * preview.fit) : 0
                width: Math.max(3, Math.round(modelData.width * preview.fit))
                height: Math.max(3, Math.round(modelData.height * preview.fit))
                z: modelData.z
                clip: true

                Rectangle {
                    anchors.fill: parent
                    color: "#101010"
                    border.color: tileBox.shown ? "#8a8a8a" : "#454545"
                    border.width: 1
                }
                // Colour thumbnails on purpose: effect overlays do not
                // render under this environment's backends (probed), and
                // recognisable windows matter more here than monochrome.
                ScreencopyView {
                    id: shot
                    anchors.fill: parent
                    captureSource: preview.active ? tileBox.modelData.toplevel.wayland ?? null : null
                    live: preview.active
                    paintCursor: false
                    visible: hasContent
                    onHasContentChanged: tileBox.shown = hasContent
                }
                AppMark {
                    anchors.centerIn: parent
                    visible: !shot.hasContent
                    width: Math.min(parent.width * .55, 26)
                    height: width
                    source: Quickshell.iconPath(tileBox.modelData.ipc?.class ?? "", true)
                    fallback: tileBox.modelData.ipc?.class ?? tileBox.modelData.ipc?.title ?? "?"
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: preview.active
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const wayland = tileBox.modelData.toplevel?.wayland;
                        if (!wayland || typeof wayland.activate !== "function")
                            return;
                        preview.controller.close();
                        wayland.activate();
                    }
                }
            }
        }
    }
}
