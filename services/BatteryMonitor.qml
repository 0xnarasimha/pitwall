import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../engine/Battery.js" as Battery

// UPower display device, gated on visibility like the /proc telemetry:
// while inactive nothing is bound, so no D-Bus properties are tracked and
// the plate falls back to unavailable. UPower itself only notifies on
// change — there is no polling timer to stop.
Scope {
    id: root
    required property bool active
    readonly property var device: active ? UPower.displayDevice : null
    readonly property bool available: !!(device && device.isLaptopBattery)
    readonly property var percent: available ? Battery.percent(device.percentage) : null
    readonly property string status: Battery.statusText(percent, active ? UPower.onBattery : false)
    readonly property int blockCount: Battery.blocks(percent, totalBlocks)
    readonly property int totalBlocks: 12
}
