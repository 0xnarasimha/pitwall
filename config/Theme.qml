import QtQuick

// D4 design tokens. Plain object instantiated once in shell.qml and
// injected; deliberately not a directory singleton.
QtObject {
    // Colour (greyscale)
    readonly property color paper: "#050505"
    readonly property color instrument: "#0B0B0B"
    readonly property color terrain: "#181818"
    readonly property color draftingGrid: "#292929"
    readonly property color structure: "#454545"
    readonly property color asphalt: "#707070"
    readonly property color secondaryInk: "#858585"
    readonly property color primary: "#D8D8D8"
    readonly property color selected: "#FFFFFF"

    // Translucent dark tints over the xray-blurred wallpaper backdrop:
    // the wallpaper shows faintly through, lines/text stay opaque.
    readonly property color sceneBg: "#cc050505"
    readonly property color panelBg: "#d90b0b0b"
    readonly property color barBg: "#e6050505"

    // Type: Inter for labels and readings (Ink component).
    readonly property string fontFamily: "Inter"
    readonly property int titleSize: 18
    readonly property int searchSize: 22
    readonly property int resultSize: 16
    readonly property int instrumentSize: 13
    readonly property int annotationSize: 11
    readonly property int microSize: 10

    // Line weights at home scale (design px)
    readonly property real terrainLineWidth: 0.5
    readonly property real gridLineWidth: 0.5
    readonly property real structureLineWidth: 0.75
    readonly property real markingLineWidth: 1
    readonly property real trackEdgeLineWidth: 1.5
    readonly property real selectionLineWidth: 2

    // Motion
    readonly property int lapDurationMs: 35000
    readonly property int selectionEmphasisMs: 120
    readonly property int cameraEaseMs: 240
}
