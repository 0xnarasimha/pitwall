.pragma library

// Small Euclidean helpers shared by label placement and camera validation.
// Rectangles use {x, y, width, height}; circles are represented by a center
// and radius.  This deliberately uses distance to the rectangle (rounded
// corners), rather than expanding a square by the radius.

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value));
}

function rectBounds(rect) {
    var x = Number(rect.x);
    var y = Number(rect.y);
    var width = Number(rect.width);
    var height = Number(rect.height);
    return {
        left: Math.min(x, x + width),
        right: Math.max(x, x + width),
        top: Math.min(y, y + height),
        bottom: Math.max(y, y + height)
    };
}

function pointInRect(point, rect) {
    var b = rectBounds(rect);
    return point.x >= b.left && point.x <= b.right
            && point.y >= b.top && point.y <= b.bottom;
}

function pointToRectDistance(point, rect) {
    var b = rectBounds(rect);
    var dx = Math.max(b.left - point.x, 0, point.x - b.right);
    var dy = Math.max(b.top - point.y, 0, point.y - b.bottom);
    return Math.hypot(dx, dy);
}

function circleRectClearance(center, radius, rect) {
    return pointToRectDistance(center, rect) - Math.max(0, Number(radius));
}

function pointToSegmentDistance(point, a, b) {
    var abx = b.x - a.x;
    var aby = b.y - a.y;
    var lengthSq = abx * abx + aby * aby;
    var t = 0;
    if (lengthSq > 0)
        t = clamp(((point.x - a.x) * abx + (point.y - a.y) * aby) / lengthSq, 0, 1);

    var nearestX = a.x + t * abx;
    var nearestY = a.y + t * aby;
    return Math.hypot(point.x - nearestX, point.y - nearestY);
}

function segmentsIntersect(p1, p2, p3, p4) {
    function orientation(a, b, c) {
        var value = (b.y - a.y) * (c.x - b.x) - (b.x - a.x) * (c.y - b.y);
        if (Math.abs(value) < 1e-12)
            return 0;
        return value > 0 ? 1 : 2;
    }

    function onSegment(a, b, c) {
        return b.x <= Math.max(a.x, c.x) && b.x >= Math.min(a.x, c.x)
                && b.y <= Math.max(a.y, c.y) && b.y >= Math.min(a.y, c.y);
    }

    var o1 = orientation(p1, p2, p3);
    var o2 = orientation(p1, p2, p4);
    var o3 = orientation(p3, p4, p1);
    var o4 = orientation(p3, p4, p2);

    if (o1 !== o2 && o3 !== o4)
        return true;
    if (o1 === 0 && onSegment(p1, p3, p2))
        return true;
    if (o2 === 0 && onSegment(p1, p4, p2))
        return true;
    if (o3 === 0 && onSegment(p3, p1, p4))
        return true;
    if (o4 === 0 && onSegment(p3, p2, p4))
        return true;
    return false;
}

function segmentToRectDistance(a, b, rect) {
    if (pointInRect(a, rect) || pointInRect(b, rect))
        return 0;

    var bounds = rectBounds(rect);
    var corners = [
        { x: bounds.left, y: bounds.top },
        { x: bounds.right, y: bounds.top },
        { x: bounds.right, y: bounds.bottom },
        { x: bounds.left, y: bounds.bottom }
    ];

    var minimum = Infinity;
    for (var i = 0; i < corners.length; i++) {
        var c1 = corners[i];
        var c2 = corners[(i + 1) % corners.length];
        if (segmentsIntersect(a, b, c1, c2))
            return 0;
        minimum = Math.min(minimum,
                           pointToSegmentDistance(c1, a, b),
                           pointToSegmentDistance(c2, a, b),
                           pointToSegmentDistance(a, c1, c2),
                           pointToSegmentDistance(b, c1, c2));
    }
    return minimum;
}

function segmentCircleClearance(a, b, center, radius) {
    return pointToSegmentDistance(center, a, b) - Math.max(0, Number(radius));
}

function hit(cars, x, y, selectedId) {
    let best = Infinity, id = "";
    for (const car of cars) {
        if (car.tag && pointInRect({x,y},car.tag)) return car.id;
        const d = Math.hypot(car.x - x, car.y - y);
        if (d > 20 && !(car.scale > 1 && d <= car.scale*17)) continue;
        if (d < best || (d === best && (!id || car.id === selectedId))) {
            best = d;
            id = car.id;
        }
    }
    return id;
}

function overlaps(a, b, space) {
    return a.x < b.x+b.width+space && b.x < a.x+a.width+space
        && a.y < b.y+b.height+space && b.y < a.y+a.height+space;
}
