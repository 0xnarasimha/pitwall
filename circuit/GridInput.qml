import QtQuick
import "../engine"
import "../engine/CollisionMath.js" as Collision

MouseArea {
    id: pad
    required property BrowseModel controller
    required property var cars
    property string tapped: ""
    property point origin
    property int page
    property real pending: 0
    property bool rotating: false
    readonly property real dragLimit: 10
    preventStealing: true

    onPressed: mouse => {
        origin = Qt.point(mouse.x, mouse.y);
        page = controller.page;
        tapped = controller.actionMode ? "" : Collision.hit(cars, mouse.x, mouse.y, controller.selectedId);
    }
    onPositionChanged: mouse => {
        if (tapped && Math.hypot(mouse.x-origin.x, mouse.y-origin.y) >= dragLimit)
            tapped = "";
    }
    onCanceled: tapped = ""
    onReleased: mouse => {
        if (tapped && page === controller.page && !controller.actionMode &&
                Math.hypot(mouse.x-origin.x, mouse.y-origin.y) < dragLimit)
            controller.activate(tapped);
        tapped = "";
    }
    onWheel: event => {
        const ctrl = !!(event.modifiers & Qt.ControlModifier);
        if (ctrl !== rotating) pending = 0;
        rotating = ctrl;
        pending += event.angleDelta.y / 120;
        const steps = Math.trunc(pending);
        pending -= steps;
        if (steps) {
            if (ctrl) controller.rotate(steps);
            else controller.move(-steps);
        }
        event.accepted = true;
    }
}
