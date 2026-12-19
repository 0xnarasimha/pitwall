.pragma library

// Pure lap interpolation over the 2048 equal-arc samples from A2.
// Points carry {x,y,progress,heading,timeFraction}; progress is the distance
// fraction and timeFraction the normalized speed-weighted lap time.

function wrap01(value) {
    var v = Number(value) % 1;
    return v < 0 ? v + 1 : v;
}

function wrapPi(angle) {
    var twoPi = 2 * Math.PI;
    var a = Number(angle) % twoPi;
    if (a > Math.PI)
        a -= twoPi;
    else if (a < -Math.PI)
        a += twoPi;
    return a;
}

function lerp(a, b, t) {
    return a + (b - a) * t;
}

function lerpHeading(a, b, t) {
    return wrapPi(a + wrapPi(b - a) * t);
}

function atDistance(points, fraction) {
    if (!points || points.length === 0)
        return { x: 0, y: 0, heading: 0, progress: 0 };

    var n = points.length;
    var p = wrap01(fraction);
    var scaled = p * n;
    var i = Math.floor(scaled) % n;
    var f = scaled - Math.floor(scaled);
    var a = points[i];
    var b = points[(i + 1) % n];

    var progressB = b.progress;
    if (i === n - 1)
        progressB = 1;
    return {
        x: lerp(a.x, b.x, f),
        y: lerp(a.y, b.y, f),
        heading: lerpHeading(a.heading, b.heading, f),
        progress: wrap01(lerp(a.progress, progressB, f))
    };
}

function atTime(points, time) {
    if (!points || points.length === 0)
        return { x: 0, y: 0, heading: 0, progress: 0 };

    var n = points.length;
    var t = wrap01(time);

    // Binary search: largest index whose timeFraction <= t.
    var lo = 0;
    var hi = n - 1;
    while (lo < hi) {
        var mid = Math.floor((lo + hi + 1) / 2);
        if (points[mid].timeFraction <= t)
            lo = mid;
        else
            hi = mid - 1;
    }

    var i = lo;
    var a = points[i];
    var b = points[(i + 1) % n];
    var t1 = i === n - 1 ? 1 : b.timeFraction;
    var span = t1 - a.timeFraction;
    var f = span > 0 ? (t - a.timeFraction) / span : 0;
    f = Math.max(0, Math.min(1, f));

    var progressB = i === n - 1 ? 1 : b.progress;
    return {
        x: lerp(a.x, b.x, f),
        y: lerp(a.y, b.y, f),
        heading: lerpHeading(a.heading, b.heading, f),
        progress: wrap01(lerp(a.progress, progressB, f))
    };
}
