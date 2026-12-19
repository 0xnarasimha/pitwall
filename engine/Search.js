.pragma library

// Pure, deterministic application search.  Rows are plain objects produced by
// ApplicationService; this module never mutates its input array or rows.

function normalize(value) {
    if (value === null || value === undefined)
        return "";
    return String(value)
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .toLowerCase()
        .trim()
        .replace(/\s+/g, " ");
}

function subsequenceScore(query, text) {
    var queryIndex = 0;
    var lastMatch = -1;
    var gaps = 0;

    for (var i = 0; i < text.length && queryIndex < query.length; i++) {
        if (text.charAt(i) === query.charAt(queryIndex)) {
            if (lastMatch >= 0)
                gaps += i - lastMatch - 1;
            lastMatch = i;
            queryIndex++;
        }
    }

    if (queryIndex !== query.length)
        return 0;
    return Math.max(51, 60 - gaps);
}

function fieldScore(query, value) {
    var q = normalize(query);
    var text = normalize(value);
    if (!q || !text)
        return 0;
    if (text === q)
        return 100;
    if (text.indexOf(q) === 0)
        return 90;

    var words = text.split(/[\s\-_.]+/);
    for (var i = 0; i < words.length; i++) {
        if (words[i].indexOf(q) === 0)
            return 80;
    }

    if (text.indexOf(q) >= 0)
        return 70;
    return subsequenceScore(q, text);
}

function maxFieldScore(query, values, factor) {
    var best = 0;
    if (!values)
        return 0;
    for (var i = 0; i < values.length; i++)
        best = Math.max(best, fieldScore(query, values[i]) * factor);
    return best;
}

function scoreRow(row, query) {
    if (!row)
        return 0;

    var score = fieldScore(query, row.name);
    score = Math.max(score, maxFieldScore(query, row.aliases, 0.95));
    score = Math.max(score, fieldScore(query, row.genericName) * 0.5);
    score = Math.max(score, fieldScore(query, row.comment) * 0.5);
    score = Math.max(score, maxFieldScore(query, row.keywords, 0.5));
    return score;
}

function usesOf(row) {
    var uses = Number(row ? row.uses : 0);
    return isFinite(uses) && uses > 0 ? uses : 0;
}

function compareDefault(a, b) {
    var pinnedA = a && a.pinned ? 1 : 0;
    var pinnedB = b && b.pinned ? 1 : 0;
    if (pinnedA !== pinnedB)
        return pinnedB - pinnedA;

    var usesA = usesOf(a);
    var usesB = usesOf(b);
    if (usesA !== usesB)
        return usesB - usesA;

    var nameA = normalize(a ? a.name : "");
    var nameB = normalize(b ? b.name : "");
    if (nameA !== nameB)
        return nameA < nameB ? -1 : 1;

    var idA = String(a && a.id ? a.id : "");
    var idB = String(b && b.id ? b.id : "");
    if (idA !== idB)
        return idA < idB ? -1 : 1;
    return 0;
}

function rank(rows, query) {
    var input = rows ? rows.slice() : [];
    var q = normalize(query);

    if (!q)
        return input.sort(compareDefault);

    var scored = [];
    for (var i = 0; i < input.length; i++) {
        var score = scoreRow(input[i], q);
        if (score > 0)
            scored.push({ row: input[i], score: score });
    }

    scored.sort(function (a, b) {
        if (a.score !== b.score)
            return b.score - a.score;
        return compareDefault(a.row, b.row);
    });

    return scored.map(function (entry) { return entry.row; });
}
