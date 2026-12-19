pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../circuit"
import "../components"
import "../config"
import "../services"
import "../engine"
import "../engine/GridLayout.js" as Layout
import "../telemetry"

Rectangle {
    id: scene
    required property CircuitData circuit
    required property Theme theme
    required property Dimensions dimensions
    required property LauncherController controller
    required property bool active
    readonly property bool compact: controller.inspectMode
    readonly property bool inputFocused: tower.inputFocused
    readonly property alias camera: view
    readonly property alias monitor: telemetry
    readonly property alias battery: batteryMonitor
    readonly property alias batteryPlate: batteryPlate
    readonly property alias media: mediaMonitor
    readonly property alias mediaPlate: mediaPlate
    readonly property alias race: clock
    readonly property bool ready: world.ready && circuit.annotations.length > 0
    readonly property real zoom: world.zoom
    readonly property var entries: active ? controller.pageRows : []
    readonly property var cars: ready ? Layout.grid(entries, clock.slotIds, circuit.points,
        clock.clock, view.angle, zoom, controller.selectedId, compact, world.labels,
        world.shift, view.focusAmount) : []
    readonly property var selectedCar: cars.find(c => c.id === controller.selectedId) ?? null
    // Home overview only: the road crosses this clearing once the camera
    // turns or tracks a car, and captures must not run while zoomed.
    readonly property bool workspaceVisible: active && ready && !controller.lyricMode && !compact && !controller.actionMode &&
        !controller.following && view.focusAmount === 0 &&
        Math.abs(view.angle - dimensions.homeAngle) < 0.01
    readonly property bool workspaceLoaded: !workspaceVisible || workspacePreview.tiles.length === 0 ||
        workspacePreview.anyShown
    onEntriesChanged: clock.setActiveIds(entries.map(e => e.id))
    onActiveChanged: {
        if (active) tower.focusInput();
    }
    Component.onCompleted: {
        clock.setActiveIds(entries.map(e => e.id));
        if (active) tower.focusInput();
    }
    width: dimensions.canvasWidth
    height: dimensions.canvasHeight
    color: theme.sceneBg
    clip: true

    RaceEngine {
        id: clock
        points: scene.circuit.points
        active: scene.active && !scene.controller.lyricMode && scene.ready && scene.entries.length > 0
        clock: .4319615716670517 // start on the approved infield straight
    }
    CameraController {
        id: view
        controller: scene.controller
        active: scene.active
        homeAngle: scene.dimensions.homeAngle
        readonly property int slot: clock.slotForId(scene.controller.selectedId)
        selectedPoint: scene.ready && slot >= 0 ? clock.positionForSlot(slot) : null
    }
    SystemMonitor {
        id: telemetry
        active: scene.active
    }
    BatteryMonitor {
        id: batteryMonitor
        active: scene.active && !scene.compact && view.focusAmount === 0
    }
    MediaMonitor {
        id: mediaMonitor
        active: scene.active && !scene.compact && view.focusAmount === 0
    }
    LyricsMonitor {
        id: lyricsMonitor
        active: scene.active && scene.controller.lyricMode
        player: mediaMonitor.player
    }
    SpectrumMonitor {
        id: spectrumMonitor
        active: scene.active && !scene.compact && (view.focusAmount === 0 || scene.controller.lyricMode)
        player: mediaMonitor.player
    }
    Connections {
        target: scene.controller
        function onLyricToggle() { mediaMonitor.toggle(); }
        function onLyricSeek(delta) { mediaMonitor.seek(mediaMonitor.position + delta); }
    }
    Connections {
        target: mediaMonitor
        function onHasPlayerChanged() {
            if (!mediaMonitor.hasPlayer)
                scene.controller.closeLyrics();
        }
    }
    Repeater {
        model: 60
        Item {
            required property int index
            x: 80 + 160 * (index % 12)
            y: 220 + 160 * Math.floor(index / 12)
            visible: x > 340 || y > 320
            Rectangle { x: -4; width: 9; height: 1; color: scene.theme.draftingGrid }
            Rectangle { y: -4; height: 9; width: 1; color: scene.theme.draftingGrid }
        }
    }
    CircuitWorld {
        id: world
        anchors.fill: parent
        theme: scene.theme
        points: scene.circuit.points
        annotations: scene.circuit.annotations
        angle: view.angle
        focusAmount: view.focusAmount
        subject: view.subject
        compact: scene.compact
        cars: scene.cars
    }
    MapKey {
        x: 44
        y: 103
        visible: world.ready && !scene.compact && view.focusAmount === 0
        angle: world.angle
        zoom: world.zoom
    }
    SelectionOverlay {
        anchors.fill: parent
        opacity: 1 - view.focusAmount
        car: scene.selectedCar
        cars: scene.cars
        labels: world.labels
        compact: scene.compact
        showWorkspace: scene.workspaceVisible
    }
    Item {
        anchors.fill: parent
        Repeater {
            model: scene.cars.length
            RaceCar {
                required property int index
                pose: scene.cars[index]
            }
        }
    }
    GridInput {
        anchors.fill: parent
        enabled: scene.active && !scene.controller.lyricMode
        cars: scene.cars
        controller: scene.controller
    }
    // Plates sit above GridInput: its full-scene MouseArea would otherwise
    // swallow every click aimed at them.
    BatteryPlate {
        id: batteryPlate
        x: 44
        y: 318
        visible: world.ready && !scene.compact && view.focusAmount === 0
        monitor: batteryMonitor
    }
    MediaPlate {
        id: mediaPlate
        x: 44
        y: 410
        visible: world.ready && !scene.compact && view.focusAmount === 0 && !scene.controller.lyricMode
        monitor: mediaMonitor
        spectrum: spectrumMonitor
        onPlayPauseRequested: { mediaMonitor.toggle(); tower.focusInput(); }
        onNextRequested: { mediaMonitor.next(); tower.focusInput(); }
        onPreviousRequested: { mediaMonitor.previous(); tower.focusInput(); }
        onOpenRequested: scene.controller.openLyrics()
    }
    WorkspacePreview {
        id: workspacePreview
        x: 978
        y: 594
        visible: scene.workspaceVisible
        active: scene.workspaceVisible
        controller: scene.controller
        monitor: scene.controller.targetScreen ? Hyprland.monitorFor(scene.controller.targetScreen) : null
    }
    ControlTower {
        id: tower
        controller: scene.controller
        compact: scene.compact
        x: scene.dimensions.trackPivot.x - width/2
        y: scene.dimensions.trackPivot.y - height/2
        notice: scene.controller.catalog.notice
    }
    ApplicationDetails {
        x: scene.dimensions.detailPlateX
        y: scene.dimensions.detailPlateY
        visible: !scene.compact
        entry: scene.controller.selected
    }
    Telemetry {
        x: scene.dimensions.telemetryX
        y: scene.dimensions.telemetryY
        visible: !scene.compact
        monitor: telemetry
    }
    Sheet {
        anchors.fill: parent
        theme: scene.theme
        dimensions: scene.dimensions
        controller: scene.controller
    }
    LyricView {
        anchors.fill: parent
        visible: scene.controller.lyricMode
        monitor: mediaMonitor
        lyrics: lyricsMonitor
        spectrum: spectrumMonitor
        onToggleRequested: mediaMonitor.toggle()
        onNextRequested: mediaMonitor.next()
        onPreviousRequested: mediaMonitor.previous()
        onSeekRequested: t => mediaMonitor.seek(t)
    }
    Ink {
        visible: scene.circuit.failed || world.failed
        x: 44
        y: 60
        text: "Circuit unavailable  /  Type to search  /  Esc to close"
    }
}
