import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "config"
import "launcher"

// Opt-in software-rendered lifecycle and frame-clock measurements.
ShellRoot {
    id: bench
    Theme { id: paletteInk }
    Dimensions { id: dims }
    CircuitData { id: track }
    LauncherController { id: browser }
    readonly property bool enabled: Qt.platform.pluginName === "offscreen" && Quickshell.env("PITWALL_BENCH") === "1"
    property int cycles: 0
    property double requested: 0
    property double last: 0
    property double start: 0
    property var opens: []
    property var queries: []
    property var intervals: []
    property int idleTick: 0
    property var idleCpu
    property var idleRam
    property int laps: 0
    property real phase: 0

    function check(ok, description) {
        if (!ok) {
            console.error("FAIL", cycles, description);
            Qt.quit();
        }
    }
    function report(name, values) {
        values.sort((a,b) => a-b);
        console.log(name, "n", values.length, "median", values[Math.floor(values.length/2)],
                    "p95", values[Math.ceil(.95*values.length)-1], "ms");
    }
    function openOne() {
        requested = Date.now();
        browser.open();
        check(browser.opened && !browser.query && browser.pageRows.length === 12, "reset");
    }
    function displayed() {
        check(scene.inputFocused && scene.cars.length === 12, "focus/grid");
        if (cycles <= 110) {
            check(scene.race.active && scene.monitor.active, "active");
            browser.close();
            check(!browser.opened && !scene.race.active && !scene.monitor.active, "idle");
            if (cycles === 10 || cycles === 60 || cycles === 110) {
                rss.reload();
                console.log("RSS after",cycles, rss.text().match(/VmRSS:\s+(\d+) kB/)[1],"KiB");
            }
            next.start();
            return;
        }
        for (let i=0; i<30; ++i) {
            const q = ["kitty","zen","calculator","firefox","thunar","obsidian"][i%6];
            const t = Date.now();
            browser.setQuery(q);
            check(browser.selectedId.toLowerCase().includes(q),"query " + q);
            queries.push(Date.now()-t);
        }
        browser.setQuery("");
        report("warm open to offscreen swap",opens);
        report("query to selection",queries);
        phase = scene.race.clock;
        start = Date.now();
        navigate.start();
        finish.start();
    }
    FileView { id: rss; path: "/proc/self/status"; blockAllReads: true }
    Window {
        visible: bench.enabled && browser.opened
        width: 1920
        height: 1080
        onFrameSwapped: {
            if (!bench.requested || !browser.opened) return;
            ++bench.cycles;
            if (bench.cycles > 10 && bench.cycles <= 20) bench.opens.push(Date.now()-bench.requested);
            bench.requested = 0;
            Qt.callLater(bench.displayed);
        }
        PitwallScene {
            id: scene
            circuit: track
            controller: browser
            dimensions: dims
            theme: paletteInk
            active: browser.opened
        }
    }
    Connections {
        target: scene.race
        function onTickChanged() {
            if (!bench.start) return;
            const now = Date.now();
            if (bench.last && now-bench.start <= 60000) bench.intervals.push(now-bench.last);
            bench.last = now;
            if (scene.race.clock < bench.phase) ++bench.laps;
            bench.phase = scene.race.clock;
            // During a follow pan the selected car crosses off-screen for a
            // few frames; its tag can only be demanded while it is visible.
            const sc = scene.selectedCar;
            const onScreen = sc && sc.x >= 100 && sc.x <= 1820 && sc.y >= 120 && sc.y <= 960;
            if (!(scene.cars.length === 12 && sc && (!onScreen || sc.tag)))
                console.error("LOST cars", scene.cars.length, "pageRows", browser.pageRows.length,
                              "sel", browser.selectedId, "index", browser.index, "page", browser.page,
                              "car", sc ? JSON.stringify(sc.tag) : "null",
                              "slots", scene.race.slotIds.join(","), "following", browser.following,
                              "zoom", scene.zoom, "angle", scene.camera.angle);
            bench.check(scene.cars.length === 12 && sc && (!onScreen || sc.tag), "selection lost");
        }
    }
    Timer {
        property bool started: false
        running: !started && bench.enabled && scene.ready && browser.rows.length >= 24
        interval: 1
        onTriggered: { started = true; bench.openOne(); }
    }
    Timer { id: next; interval: 12; onTriggered: bench.openOne() }
    Timer {
        id: navigate
        repeat: true
        interval: 750
        property int direction: 1
        onTriggered: {
            if (browser.index >= 21) direction = -1;
            if (browser.index <= 0) direction = 1;
            browser.move(direction);
        }
    }
    Timer {
        id: finish
        interval: 71500
        onTriggered: {
            navigate.stop();
            // Closing clears telemetry history by design; read counts first.
            const cpuLen = scene.monitor.cpu.length;
            const ramLen = scene.monitor.ram.length;
            browser.close();
            bench.report("60s frame-clock proxy",bench.intervals);
            bench.check(bench.laps >= 2 && cpuLen === 60 && ramLen === 60, "lap/sample count");
            bench.idleTick = scene.race.tick;
            bench.idleCpu = scene.monitor.cpu;
            bench.idleRam = scene.monitor.ram;
            idle.start();
        }
    }
    Timer {
        id: idle
        interval: 1500
        onTriggered: {
            bench.check(bench.idleTick === scene.race.tick && bench.idleCpu === scene.monitor.cpu &&
                        bench.idleRam === scene.monitor.ram && !browser.opened, "hidden clock or poll");
            console.log("DONE",bench.laps,"lap crossings",bench.idleTick,"ticks");
            Qt.quit();
        }
    }
    Timer { running: true; interval: 95000; onTriggered: bench.check(false,"timeout") }
}
