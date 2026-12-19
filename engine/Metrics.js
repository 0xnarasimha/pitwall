.pragma library

// Pure parsers and calculations for /proc telemetry.  Keeping this logic free
// of QML objects lets qmltestrunner exercise it without a Wayland session.

function numberOrNull(value) {
    if (value === null || value === undefined || value === "")
        return null;
    var number = Number(value);
    return isFinite(number) ? number : null;
}

function parseCpuCounters(text) {
    if (!text)
        return null;

    var lines = String(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        var fields = lines[i].trim().split(/\s+/);
        if (fields[0] !== "cpu" || fields.length < 9)
            continue;

        var values = [];
        for (var j = 1; j <= 8; j++) {
            var value = numberOrNull(fields[j]);
            if (value === null || value < 0)
                return null;
            values.push(value);
        }

        var total = 0;
        for (var k = 0; k < values.length; k++)
            total += values[k];

        return { total: total, idle: values[3] + values[4] };
    }
    return null;
}

function cpuPercent(previous, current) {
    if (!previous || !current)
        return null;

    var previousTotal = numberOrNull(previous.total);
    var previousIdle = numberOrNull(previous.idle);
    var currentTotal = numberOrNull(current.total);
    var currentIdle = numberOrNull(current.idle);
    if (previousTotal === null || previousIdle === null
            || currentTotal === null || currentIdle === null)
        return null;

    var totalDelta = currentTotal - previousTotal;
    var idleDelta = currentIdle - previousIdle;
    if (totalDelta <= 0 || idleDelta < 0 || idleDelta > totalDelta)
        return null;

    var percent = 100 * (1 - idleDelta / totalDelta);
    if (!isFinite(percent))
        return null;
    return Math.max(0, Math.min(100, percent));
}

function parseMeminfo(text) {
    if (!text)
        return null;

    var values = {};
    var lines = String(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        var match = lines[i].match(/^([A-Za-z0-9_]+):\s+([0-9]+(?:\.[0-9]+)?)/);
        if (match)
            values[match[1]] = Number(match[2]);
    }

    var total = numberOrNull(values.MemTotal);
    var available = numberOrNull(values.MemAvailable);
    if (total === null || total <= 0 || available === null || available < 0)
        return null;

    var used = Math.max(0, Math.min(total, total - available));
    return {
        total: total,
        available: available,
        used: used,
        percent: 100 * used / total
    };
}

function appendSample(series, value, maximum) {
    var limit = Math.max(1, Math.floor(Number(maximum) || 60));
    var next = series ? series.slice() : [];
    var sample = numberOrNull(value);
    next.push(sample === null ? null : sample);
    while (next.length > limit)
        next.shift();
    return next;
}

function formatPercent(value) {
    var percent = numberOrNull(value);
    return percent === null ? "—" : Math.round(percent) + "%";
}
