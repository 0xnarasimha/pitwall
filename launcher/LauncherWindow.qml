import QtQuick
import Quickshell
import Quickshell.Wayland
import "../config"
import "../services"

// One instance per screen; only the controller's target is visible.
PanelWindow {
    id: root

    required property LauncherController controller
    required property Theme theme
    required property Dimensions dimensions
    required property CircuitData circuit
    required property var shellScreen

    readonly property bool targeted: controller.opened && controller.targetScreen === shellScreen

    // Target screen removed while open: don't leave the controller
    // believing a dead screen is showing.
    Component.onDestruction: {
        if (controller.opened && controller.targetScreen === shellScreen)
            controller.close();
    }

    visible: targeted
    color: theme.sceneBg
    WlrLayershell.namespace: "pitwall-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: targeted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Rectangle {
        anchors.fill: parent
        color: root.theme.sceneBg
    }

    // 1920x1080 logical canvas fitted on this screen (D2): scaled once,
    // centred, spare space stays transparent (wallpaper shows through).
    PitwallScene {
        theme: root.theme
        dimensions: root.dimensions
        circuit: root.circuit
        controller: root.controller
        active: root.targeted
        x: root.dimensions.offsetXFor(root.width, root.height)
        y: root.dimensions.offsetYFor(root.width, root.height)
        scale: root.dimensions.scaleFor(root.width, root.height)
        transformOrigin: Item.TopLeft
    }

}
