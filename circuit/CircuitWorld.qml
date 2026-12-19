import QtQuick
import "../config"
import "../engine/CameraMath.js" as Camera
import "../engine/GridLayout.js" as Layout

Item {
    id: root
    property Theme theme: Theme {}
    required property var points
    required property var annotations
    required property real angle
    property bool compact: false
    property var cars: []
    property real focusAmount: 0
    property point subject: Qt.point(0,0)
    readonly property real overview: Camera.fit(points, angle)
    readonly property real zoom: overview * (1 + 1.8*focusAmount)
    readonly property point shift: {
        if (!focusAmount) return Qt.point(0,0);
        const p = Camera.project(subject,angle,overview*2.8);
        return Qt.point((1250-p.x)*focusAmount, (520-p.y)*focusAmount);
    }
    readonly property var labels: focusAmount > 0 ? [] : Layout.labels(points, annotations, angle, zoom, compact)
    readonly property bool ready: art.ready && zoom > 0
    readonly property bool failed: art.failed

    CircuitRenderer {
        id: art
        theme: root.theme
        x: Camera.PIVOT_X + root.shift.x
        y: Camera.PIVOT_Y + root.shift.y
        scale: root.zoom
        rotation: root.angle
        visible: root.ready
    }
    CircuitAnnotations {
        anchors.fill: parent
        theme: root.theme
        visible: root.ready
        labels: root.labels
        cars: root.cars
    }
}
