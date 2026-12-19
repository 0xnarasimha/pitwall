import QtQuick
import Quickshell
import "services"

// Only run with the isolated .desktop files installed by test_dispatch.py.
ShellRoot {
    LauncherController { id: browser }
    Timer {
        property bool started: false
        interval: 1
        running: !started && Qt.platform.pluginName === "offscreen" && !!Quickshell.env("PITWALL_TEST") && browser.rows?.length > 0
        onTriggered: {
            started = true;
            browser.open();
            const mode = Quickshell.env("PITWALL_TEST");
            if (browser.results.length !== 1 || browser.selectedId !== "pitwall-test")
                throw new Error("unexpected application list");
            console.log("PIN", browser.selected.pinned, "USES", browser.selected.uses);
            if (mode === "normal") browser.pin();
            if (mode === "action") browser.toggleActions();
            browser.activateSelected();
            browser.activateSelected();
            console.log("CLOSED", !browser.opened);
            finish.start();
        }
    }
    Timer {
        id: finish
        interval: 250
        onTriggered: Qt.quit()
    }
    Timer { running: true; interval: 3000; onTriggered: Qt.quit() }
}
