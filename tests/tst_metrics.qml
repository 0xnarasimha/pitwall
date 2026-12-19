import QtQuick
import QtTest
import "../engine/Metrics.js" as Metrics

TestCase {
    name: "Metrics"

    function test_cpuPercentKnownDelta() {
        const previous = Metrics.parseCpuCounters(
                    "cpu  100 0 100 800 100 0 0 0 0 0\ncpu0 1 2 3 4 5 6 7 8 9 0\n");
        const current = Metrics.parseCpuCounters(
                    "cpu  150 0 150 900 100 0 0 0 0 0\ncpu0 2 2 3 4 5 6 7 8 9 0\n");

        verify(previous !== null);
        verify(current !== null);
        compare(previous.total, 1100);
        compare(previous.idle, 900);
        compare(Metrics.cpuPercent(previous, current), 50);
    }

    function test_cpuPercentRejectsInvalidSamples() {
        compare(Metrics.cpuPercent(null, { total: 10, idle: 5 }), null);
        compare(Metrics.cpuPercent({ total: 100, idle: 90 },
                                   { total: 90, idle: 95 }), null);
        compare(Metrics.cpuPercent({ total: 100, idle: 90 },
                                   { total: 200, idle: 80 }), null);
        compare(Metrics.parseCpuCounters("cpu  broken\n"), null);
        compare(Metrics.parseCpuCounters(""), null);
    }

    function test_meminfoPercent() {
        const info = Metrics.parseMeminfo(
                    "MemTotal:        1000 kB\nMemAvailable:     400 kB\n");
        verify(info !== null);
        compare(info.used, 600);
        compare(info.percent, 60);
        compare(Metrics.formatPercent(info.percent), "60%");
        compare(Metrics.formatPercent(null), "—");
    }

    function test_appendSampleIsBounded() {
        let series = [];
        for (let i = 0; i < 5; i++)
            series = Metrics.appendSample(series, i, 3);
        compare(series.length, 3);
        compare(series[0], 2);
        compare(series[2], 4);
    }
}
