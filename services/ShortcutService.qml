import Quickshell
import Quickshell.Hyprland

Scope {
    id: shortcuts
    required property LauncherController controller
    GlobalShortcut {
        appid: "pitwall"
        name: "launcher"
        description: "Toggle PITWALL"
        onPressed: shortcuts.controller.toggle()
    }
    // Bare Super is a release-only Hyprland binding. Keep it separate
    // from the release of Super+Space.
    GlobalShortcut {
        appid: "pitwall"
        name: "launcherRelease"
        description: "Toggle PITWALL on Super release"
        onReleased: shortcuts.controller.toggle()
    }
}
