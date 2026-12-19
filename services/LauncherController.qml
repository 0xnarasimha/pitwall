import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../engine"

BrowseModel {
    id: root

    property ShellScreen targetScreen: null
    readonly property ApplicationService catalog: ApplicationService { active: root.opened }
    rows: catalog.rows
    dispatch: (id, action) => catalog.launch(id, action)
    onPinRequested: appId => catalog.pin(appId)
    property bool stationActive: false
    property bool pendingOpen: false
    readonly property Process station: Process {
        onExited: code => {
            const reopen = root.pendingOpen;
            root.pendingOpen = false;
            if (code !== 0) {
                root.stationActive = false;
                root.error = "Desktop view unavailable";
                root.startOpen();
            } else if (reopen) {
                // The deck open we just launched is up; close it before
                // mapping PITWALL so the two IPC calls cannot race.
                root.stationActive = false;
                Quickshell.execDetached(["qs", "-c", "x-shell", "ipc", "call", "deck", "close"]);
                root.startOpen();
            }
        }
    }
    onStationRequested: view => {
        if (!opened || station.running || view !== "settings") return;
        station.command = ["qs", "-c", "x-shell", "ipc", "call", "deck", "open", "pitwall:settings"];
        close();
        stationActive = true;
        station.running = true;
    }
    onOpenedChanged: {
        if (!opened) targetScreen = null;
    }

    function open() {
        if (opened) return;
        if (station.running) {
            pendingOpen = true;
            return;
        }
        startOpen();
    }

    function startOpen() {
        if (opened) return;
        const screen = root.resolveTargetScreen();
        if (!screen) return;
        if (stationActive) {
            stationActive = false;
            Quickshell.execDetached(["qs", "-c", "x-shell", "ipc", "call", "deck", "close"]);
        }
        targetScreen = screen;
        // Populate the Hyprland model (toplevels/monitors start empty in a
        // fresh process) so running marks and the workspace preview see
        // the current session instead of an empty one.
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) {
            Hyprland.refreshMonitors();
            Hyprland.refreshToplevels();
        }
        catalog.refresh();
        begin();
    }

    function toggle() {
        if (opened)
            close();
        else
            open();
    }

    function isOpen(): bool {
        return opened;
    }

    // The focused Hyprland monitor's screen, matched via
    // Hyprland.monitorFor(screen); fall back only on a single display.
    function resolveTargetScreen() {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0)
            return null;

        const focused = Hyprland.focusedMonitor;
        if (focused) {
            for (let i = 0; i < screens.length; i++) {
                const monitor = Hyprland.monitorFor(screens[i]);
                if (monitor && (monitor === focused || monitor.name === focused.name))
                    return screens[i];
            }
        }
        // No resolved focused monitor: only guess when there is one screen.
        return screens.length === 1 ? screens[0] : null;
    }
}
