import QtQuick
import "../engine"
import "../engine/CameraMath.js" as Camera

QtObject {
    id: view
    required property BrowseModel controller
    required property bool active
    required property var selectedPoint
    property real homeAngle: -5
    property real angle: homeAngle
    property real destination: homeAngle
    property bool manual: false
    // Blend the whole projection from overview into a tracking shot. Keep
    // the moving subject independent of the already-projected display cars.
    property real focusAmount: active && controller.following && selectedPoint ? 1 : 0
    Behavior on focusAmount {
        enabled: view.active
        NumberAnimation { duration: 300; easing.type: Easing.InOutCubic }
    }
    property point lastPoint: Qt.point(0,0)
    property point startPoint: Qt.point(0,0)
    property real travel: 1
    readonly property point subject: Qt.point(startPoint.x + (lastPoint.x-startPoint.x)*travel,
                                             startPoint.y + (lastPoint.y-startPoint.y)*travel)
    readonly property NumberAnimation pan: NumberAnimation {
        target: view
        property: "travel"
        from: 0
        to: 1
        duration: 280
        easing.type: Easing.InOutCubic
    }
    onFocusAmountChanged: {
        if (focusAmount === 0) {
            pan.stop();
            travel = 1;
            startPoint = lastPoint;
        }
    }
    onSelectedPointChanged: {
        if (!selectedPoint) return;
        if (focusAmount > 0 && Math.hypot(selectedPoint.x-lastPoint.x,selectedPoint.y-lastPoint.y)>80) {
            const old = subject;
            pan.stop();
            startPoint = old;
            pan.start();
        }
        lastPoint = Qt.point(selectedPoint.x,selectedPoint.y);
    }

    function turn(to: real, inspecting: bool) {
        animation.stop();
        manual = inspecting;
        if (manual) controller.inspectMode = true;
        destination = to;
        animation.from = angle;
        animation.to = manual ? to : angle + Camera.shortestDeltaToAngle(angle, to);
        animation.start();
    }
    onActiveChanged: {
        if (!active) {
            animation.stop();
            pan.stop();
            travel = 1;
            angle = destination = homeAngle;
            manual = false;
        }
    }
    readonly property NumberAnimation animation: NumberAnimation {
        target: view
        property: "angle"
        duration: 240
        easing.type: Easing.OutCubic
        onFinished: {
            view.angle = view.destination;
            if (!view.manual) view.controller.inspectMode = false;
        }
    }
    readonly property Connections input: Connections {
        target: view.controller
        enabled: view.active
        function onRotate(steps) {
            if (!view.controller.actionMode)
                view.turn(view.destination + 10 * steps, true);
        }
        function onHome() {
            view.pan.stop();
            view.travel = 1;
            view.startPoint = view.lastPoint;
            view.turn(view.homeAngle, false);
        }
        function onNavigation() {
            view.turn(view.selectedPoint ? Camera.normalTargetAngle(view.selectedPoint, view.homeAngle)
                                         : view.homeAngle, false);
        }
    }
}
