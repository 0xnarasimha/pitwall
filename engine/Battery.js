.pragma library

// Pure battery display logic. UPower reports a 0..1 fraction; everything
// the plate shows is derived here so qmltestrunner can pin it down.

function percent(fraction) {
    if (fraction === null || fraction === undefined)
        return null;
    const value = Number(fraction);
    if (!isFinite(value))
        return null;
    return Math.max(0, Math.min(100, Math.round(value * 100)));
}

function blocks(value, total) {
    const count = Math.max(1, Math.floor(Number(total) || 12));
    if (value === null || value === undefined || !isFinite(Number(value)))
        return 0;
    return Math.max(0, Math.min(count, Math.round(Number(value) / 100 * count)));
}

function statusText(value, onBattery) {
    if (value === null || value === undefined || !isFinite(Number(value)))
        return "NO BATTERY";
    if (Number(value) >= 100)
        return "FULL";
    return onBattery ? "DISCHARGING" : "CHARGING";
}

function formatPercent(value) {
    if (value === null || value === undefined || !isFinite(Number(value)))
        return "—";
    return Math.round(Number(value)) + "%";
}
