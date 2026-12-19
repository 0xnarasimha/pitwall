.pragma library

// Pure camera math for the rotating Interlagos world.
// World points are metres in the A2 local frame: +X right, +Y down, origin at
// the stationary tower pivot.  Screen/design coordinates use pivot (800,540),
// with 68 px reserved at every edge for the projected centerline.

var PIVOT_X = 800;
var PIVOT_Y = 540;
var EDGE_MARGIN = 68;
var LEFT_BUDGET = 732;    // 800 - 68
var RIGHT_BUDGET = 1052;  // 1920 - 68 - 800
var VERTICAL_BUDGET = 472; // 540 - 68

function wrapDegrees(value) {
    var wrapped = (Number(value) + 180) % 360;
    if (wrapped < 0)
        wrapped += 360;
    return wrapped - 180;
}

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value));
}

function rotated(point, angleDeg) {
    var a = Number(angleDeg) * Math.PI / 180;
    var c = Math.cos(a);
    var s = Math.sin(a);
    var x = Number(point.x);
    var y = Number(point.y);
    return { x: x * c - y * s, y: x * s + y * c };
}

function bounds(points, angleDeg) {
    if (!points || points.length === 0)
        return null;

    var minU = Infinity;
    var maxU = -Infinity;
    var minV = Infinity;
    var maxV = -Infinity;

    const radians = angleDeg * Math.PI / 180;
    const c = Math.cos(radians), s = Math.sin(radians);
    for (var i = 0; i < points.length; i++) {
        const p = points[i];
        const x = p.x * c - p.y * s;
        const y = p.x * s + p.y * c;
        if (!isFinite(x) || !isFinite(y))
            return null;
        minU = Math.min(minU, x);
        maxU = Math.max(maxU, x);
        minV = Math.min(minV, y);
        maxV = Math.max(maxV, y);
    }

    return { minU: minU, maxU: maxU, minV: minV, maxV: maxV };
}

function fit(points, angleDeg) {
    var b = bounds(points, angleDeg);
    if (!b)
        return 0;

    var candidates = [Infinity, Infinity, Infinity];
    if (b.minU < 0)
        candidates[0] = LEFT_BUDGET / -b.minU;
    if (b.maxU > 0)
        candidates[1] = RIGHT_BUDGET / b.maxU;

    var verticalExtent = Math.max(Math.abs(b.minV), Math.abs(b.maxV));
    if (verticalExtent > 0)
        candidates[2] = VERTICAL_BUDGET / verticalExtent;

    var scale = Math.min(candidates[0], candidates[1], candidates[2]);
    return isFinite(scale) ? scale : 0;
}

function project(point, angleDeg, scale) {
    if (!point || !isFinite(Number(point.x)) || !isFinite(Number(point.y))
            || !isFinite(Number(scale)))
        return { x: PIVOT_X, y: PIVOT_Y };

    var r = rotated(point, angleDeg);
    return {
        x: PIVOT_X + r.x * Number(scale),
        y: PIVOT_Y + r.y * Number(scale)
    };
}

function projectFitted(point, angleDeg, scale) {
    return project(point, angleDeg, scale);
}

function bearingDegrees(point) {
    return Math.atan2(Number(point.y), Number(point.x)) * 180 / Math.PI;
}

// Normal browsing: turn the selected point's bearing as far as possible
// toward the fixed right-hand selection tick, but only within the contract's
// +/-10 degree correction from the -5 degree home view.
function normalTargetAngle(point, homeDeg) {
    var home = Number(homeDeg);
    var correction = clamp(wrapDegrees(-bearingDegrees(point) - home), -10, 10);
    return home + correction;
}

function shortestDeltaToAngle(fromDeg, toDeg) {
    return wrapDegrees(Number(toDeg) - Number(fromDeg));
}
