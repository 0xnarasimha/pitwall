.pragma library

// Pure selection helpers.  Application identity is always the stable desktop
// ID; indexes are derived from the current ranked row list.

function count(rows) {
    return rows ? rows.length : 0;
}

function indexForId(rows, id) {
    if (!id)
        return -1;
    for (var i = 0; i < count(rows); i++) {
        if (rows[i] && rows[i].id === id)
            return i;
    }
    return -1;
}

function clampIndex(rows, index) {
    var total = count(rows);
    if (total === 0)
        return -1;
    var requested = Math.floor(Number(index));
    if (!isFinite(requested))
        requested = 0;
    return Math.max(0, Math.min(total - 1, requested));
}

function selectionForIndex(rows, index) {
    var clamped = clampIndex(rows, index);
    return {
        index: clamped,
        id: clamped >= 0 && rows[clamped] ? rows[clamped].id : ""
    };
}

function move(rows, currentIndex, delta) {
    var step = Math.floor(Number(delta));
    if (!isFinite(step))
        step = 0;
    return selectionForIndex(rows, Number(currentIndex) + step);
}

function moveById(rows, selectedId, delta) {
    return move(rows, indexForId(rows, selectedId), delta);
}

function pageForIndex(index, pageSize) {
    var size = Math.max(1, Math.floor(Number(pageSize) || 12));
    var value = Math.floor(Number(index));
    return value < 0 || !isFinite(value) ? 0 : Math.floor(value / size);
}

function pageStart(index, pageSize) {
    var size = Math.max(1, Math.floor(Number(pageSize) || 12));
    return pageForIndex(index, size) * size;
}

function windowStart(index, total, windowSize, currentStart) {
    var size = Math.max(1, Math.floor(Number(windowSize) || 5));
    var countValue = Math.max(0, Math.floor(Number(total) || 0));
    if (countValue === 0)
        return 0;

    var maxStart = Math.max(0, countValue - size);
    var start = Math.floor(Number(currentStart));
    if (!isFinite(start))
        start = 0;
    start = Math.max(0, Math.min(maxStart, start));

    var selected = Math.floor(Number(index));
    if (!isFinite(selected))
        selected = 0;
    selected = Math.max(0, Math.min(countValue - 1, selected));

    if (selected < start)
        start = selected;
    else if (selected >= start + size)
        start = selected - size + 1;

    return Math.max(0, Math.min(maxStart, start));
}

function selectAfterRefresh(rows, previousId, fallbackIndex) {
    var existing = indexForId(rows, previousId);
    if (existing >= 0)
        return existing;
    return clampIndex(rows, fallbackIndex);
}
