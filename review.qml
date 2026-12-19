import QtQuick
import Quickshell
import "services"
import "launcher"
import "config"

// Shared launcher, private runtime, no layer shell or synthetic desktop input.
ShellRoot {
    id: review
    Theme { id: pitTheme }
    Dimensions { id: pitDimensions }
    CircuitData { id: dataSource }
    LauncherController { id: browser }
    readonly property string directory: Quickshell.env("PITWALL_CAPTURE") || ""
    readonly property var shots: ["M4-grid", "M7-launcher", "M9-selected", "M9-search",
        "M9-action", "M9-empty", "M5-left", "M5-right", "M5-90", "M5-180", "M5-270", "M9-telemetry"]
    property int step: 0
    function prepare() {
        switch (shots[step]) {
        case "M7-launcher": browser.home(); break;
        case "M9-selected": browser.move(12); break;
        case "M9-search": browser.setQuery("firefox"); break;
        case "M9-action": browser.toggleActions(); break;
        case "M9-empty": browser.toggleActions(); browser.setQuery("zzz_no_such_app_999"); break;
        case "M5-left": browser.setQuery(""); scene.camera.turn(-15, false); break;
        case "M5-right": scene.camera.turn(5, false); break;
        case "M5-90": scene.camera.turn(90, true); break;
        case "M5-180": browser.rotate(9); break;
        case "M5-270": browser.rotate(9); break;
        case "M9-telemetry": browser.home(); break;
        }
        snapshot.restart();
    }

    function capture() {
        const shot = shots[step];
        const closeUp = ["M9-selected","M9-search"].includes(shot);
        if (!scene.ready || !scene.inputFocused || scene.cars.length !== browser.pageRows.length ||
                (shot === "M7-launcher" && (scene.cars.some(c => !c.tag?.name || !c.driver) ||
                    !scene.workspaceVisible || !scene.workspaceLoaded)) ||
                ((closeUp || browser.inspectMode) && scene.workspaceVisible) ||
                (shot === "M9-search" && (!scene.selectedCar.iconUrl || !scene.selectedCar.tag.name.includes("RUSSELL"))) ||
                (closeUp && !(scene.zoom > 2.8 && scene.selectedCar.scale >= 5 &&
                  scene.selectedCar.x > 1050 && scene.selectedCar.x < 1530 &&
                  scene.selectedCar.y > 300 && scene.selectedCar.y < 750)) ||
                (shot === "M9-telemetry" && scene.zoom > 1.35) ||
                (shot === "M7-launcher" && (!scene.batteryPlate.visible || !scene.mediaPlate.visible ||
                    (scene.battery.percent !== null && !(scene.battery.percent >= 0 && scene.battery.percent <= 100)))) ||
                (browser.selectedId && !scene.cars.some(c => c.id === browser.selectedId && c.tag)) ||
                (shot === "M9-selected" && browser.page !== 1) ||
                (shot === "M9-action" && (!browser.actions.length || !browser.actionMode || scene.zoom > 1.8)) ||
                (shot === "M9-empty" && browser.selectedId) ||
                (shot === "M9-telemetry" && !(scene.monitor.cpu.length > 1 && scene.monitor.ram.length > 1
                    && scene.monitor.cpu.slice(-1)[0] !== null && scene.monitor.ram.slice(-1)[0] !== null))) {
            console.error("Scene assertion failed", shot, scene.ready, scene.inputFocused, browser.selectedId,
                          scene.cars.length, browser.pageRows.length, scene.monitor.cpu, scene.monitor.ram,
                          scene.race.active, scene.workspaceVisible);
            Qt.quit();
            return;
        }
        console.log(shot, browser.rows.length, "apps", scene.cars.length, "cars", scene.camera.angle, "degrees");
        scene.grabToImage(result => {
            if (!result.saveToFile(directory + "/" + shot + ".png"))
                console.error("Could not save", shot);
            if (++step === shots.length) {
                browser.close();
                Qt.quit();
            } else prepare();
        });
    }
    Window {
        id: window
        width: pitDimensions.canvasWidth
        height: pitDimensions.canvasHeight
        visible: Qt.platform.pluginName === "offscreen" && !!review.directory

        PitwallScene {
            id: scene
            theme: pitTheme
            dimensions: pitDimensions
            circuit: dataSource
            controller: browser
            active: browser.opened
        }
        Timer {
            property bool started: false
            interval: 1
            running: !started && window.visible && scene.ready && browser.rows.length > 12
            onTriggered: {
                started = true;
                browser.open();
                review.prepare();
            }
        }
        Timer { id: snapshot; interval: 370; onTriggered: review.capture() }
        Timer {
            running: true
            interval: 15000
            onTriggered: {
                console.error("Capture timed out", scene.ready, dataSource.failed);
                Qt.quit();
            }
        }
    }
}
