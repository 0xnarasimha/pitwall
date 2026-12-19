import QtQuick

// D2 layout constants (design px in the 1920x1080 logical canvas) plus the
// fit of that canvas on an actual screen. Plain object instantiated once in
// shell.qml and injected; not a directory singleton. The fit is a pure
// function of the target screen size so per-screen windows never share
// mutable fit state.
QtObject {
    readonly property int canvasWidth: 1920
    readonly property int canvasHeight: 1080

    // Title strip: centred at (960, 24), height 32
    readonly property int titleStripCenterX: 960
    readonly property int titleStripCenterY: 24
    readonly property int titleStripHeight: 32

    // Track home view: pivot (800, 540), angle -5 degrees
    readonly property point trackPivot: Qt.point(800, 540)
    readonly property real homeAngle: -5

    // FIA timing tower: (664, 420), 272x240, 12 px padding.
    // Inside height 216 = 22 header + 38 query + 5x26 rows + 26 footer.
    readonly property int towerX: 664
    readonly property int towerY: 420
    readonly property int towerWidth: 272
    readonly property int towerHeight: 240
    readonly property int towerPadding: 12
    readonly property int towerHeaderHeight: 22
    readonly property int towerQueryHeight: 38
    readonly property int towerRowCount: 5
    readonly property int towerRowHeight: 26
    readonly property int towerFooterHeight: 26
    readonly property int towerInnerHeight: towerHeaderHeight + towerQueryHeight + towerRowCount * towerRowHeight + towerFooterHeight

    // Compact tower: same centre as the tower, 180x116 at (710, 482)
    readonly property int compactTowerX: 710
    readonly property int compactTowerY: 482
    readonly property int compactTowerWidth: 180
    readonly property int compactTowerHeight: 116

    // Selection tick on the tower's right edge (A3): (936, 540) normal,
    // (890, 540) compact.
    readonly property int selectionTickX: 936
    readonly property int selectionTickCompactX: 890
    readonly property int selectionTickY: 540

    // App detail plate: (32, 784), 320x228
    readonly property int detailPlateX: 32
    readonly property int detailPlateY: 784
    readonly property int detailPlateWidth: 320
    readonly property int detailPlateHeight: 228

    // Telemetry: (1600, 812), 280x198
    readonly property int telemetryX: 1600
    readonly property int telemetryY: 812
    readonly property int telemetryWidth: 280
    readonly property int telemetryHeight: 198

    // Footer baseline
    readonly property int footerBaselineY: 1054

    // Screen fit: apply min(screenW/1920, screenH/1080) once and centre the
    // canvas; spare space stays paper black.
    function scaleFor(screenWidth: real, screenHeight: real): real {
        if (screenWidth <= 0 || screenHeight <= 0)
            return 1;
        return Math.min(screenWidth / canvasWidth, screenHeight / canvasHeight);
    }

    function offsetXFor(screenWidth: real, screenHeight: real): real {
        return (screenWidth - canvasWidth * scaleFor(screenWidth, screenHeight)) / 2;
    }

    function offsetYFor(screenWidth: real, screenHeight: real): real {
        return (screenHeight - canvasHeight * scaleFor(screenWidth, screenHeight)) / 2;
    }
}
