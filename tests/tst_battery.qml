import QtQuick
import QtTest
import "../engine/Battery.js" as Battery

TestCase {
    name: "Battery"

    function test_percentClampAndNulls() {
        compare(Battery.percent(0), 0);
        compare(Battery.percent(0.21), 21);
        compare(Battery.percent(0.215), 22);
        compare(Battery.percent(1), 100);
        compare(Battery.percent(1.4), 100);
        compare(Battery.percent(-0.2), 0);
        compare(Battery.percent(null), null);
        compare(Battery.percent(undefined), null);
        compare(Battery.percent(NaN), null);
        compare(Battery.percent("x"), null);
    }

    function test_blocksAndStatus() {
        compare(Battery.blocks(null, 12), 0);
        compare(Battery.blocks(0, 12), 0);
        compare(Battery.blocks(21, 12), 3);
        compare(Battery.blocks(50, 12), 6);
        compare(Battery.blocks(100, 12), 12);
        compare(Battery.statusText(null, true), "NO BATTERY");
        compare(Battery.statusText(21, true), "DISCHARGING");
        compare(Battery.statusText(80, false), "CHARGING");
        compare(Battery.statusText(100, false), "FULL");
        compare(Battery.statusText(100, true), "FULL");
    }

    function test_plateWithFakeMonitor() {
        const c = Qt.createComponent(Qt.resolvedUrl("../telemetry/BatteryPlate.qml"));
        verify(c.status === Component.Ready, c.errorString());
        const plate = createTemporaryObject(c, this, {
            monitor: {percent: 42, status: "DISCHARGING", blockCount: 5, totalBlocks: 12}});
        compare(findChild(plate, "batteryPercent").text, "42%");
        compare(findChild(plate, "batteryStatus").text, "DISCHARGING");
        compare(findChild(plate, "batteryBar").filled, 5);
        plate.monitor = {percent: null, status: "NO BATTERY", blockCount: 0, totalBlocks: 12};
        compare(findChild(plate, "batteryPercent").text, "—");
        compare(findChild(plate, "batteryStatus").text, "NO BATTERY");
        compare(findChild(plate, "batteryBar").filled, 0);
    }
}
