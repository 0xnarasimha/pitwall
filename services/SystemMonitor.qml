import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Metrics.js" as Metrics

Scope {
    id: monitor
    required property bool active
    property var previous: null
    property var cpu: []
    property var ram: []
    onActiveChanged: {
        if (!active) {
            previous = null;
            cpu = [];
            ram = [];
        }
    }
    Timer {
        running: monitor.active
        interval: 1000
        repeat: true
        onTriggered: {
            stat.reload();
            mem.reload();
        }
    }
    FileView {
        id: stat
        path: monitor.active ? "/proc/stat" : ""
        preload: true
        printErrors: false
        function sample(value) {
            if (!monitor.active) return;
            monitor.cpu = Metrics.appendSample(monitor.cpu, Metrics.cpuPercent(monitor.previous, value), 60);
            monitor.previous = value;
        }
        onLoaded: sample(Metrics.parseCpuCounters(text()))
        onLoadFailed: sample(null)
    }
    FileView {
        id: mem
        path: monitor.active ? "/proc/meminfo" : ""
        preload: true
        printErrors: false
        function sample(value) {
            if (monitor.active)
                monitor.ram = Metrics.appendSample(monitor.ram, value?.percent, 60);
        }
        onLoaded: sample(Metrics.parseMeminfo(text()))
        onLoadFailed: sample(null)
    }
}
