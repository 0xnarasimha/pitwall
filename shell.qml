//@ pragma Env LC_CTYPE=C.UTF-8
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "config"
import "services"
import "launcher"

// Share the controller and circuit data across all screens.
ShellRoot {
    Theme {
        id: pitTheme
    }

    Dimensions {
        id: pitDimensions
    }

    LauncherController {
        id: pitController
    }

    ShortcutService { controller: pitController }

    CircuitData {
        id: pitCircuit
    }

    IpcHandler {
        target: "launcher"

        function open() {
            pitController.open();
        }

        function close() {
            pitController.close();
        }

        function toggle() {
            pitController.toggle();
        }

        function isOpen(): bool {
            return pitController.isOpen();
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: output
            required property ShellScreen modelData

            LauncherWindow {
                screen: output.modelData
                shellScreen: output.modelData
                controller: pitController
                theme: pitTheme
                dimensions: pitDimensions
                circuit: pitCircuit
            }
        }
    }
}
