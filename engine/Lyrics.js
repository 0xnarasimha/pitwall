.pragma library

// Pure synced-lyrics logic (LRCLIB LRC text -> timed lines), mirroring the
// behaviour of x-shell's Lyrics service: a line may carry several stamps,
// the current line fills over 86% of its span, indexAt is -1 in the intro.

function parse(lrc) {
    const out = [];
    if (!lrc)
        return out;
    for (const raw of String(lrc).split("\n")) {
        const text = raw.replace(/\[[^\]]*\]/g, "").trim();
        const stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
        let m;
        while ((m = stamp.exec(raw)) !== null)
            out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), text: text });
    }
    return out.sort((a, b) => a.t - b.t);
}

function indexAt(lines, pos) {
    let k = -1;
    if (lines)
        for (let i = 0; i < lines.length && lines[i].t <= pos; i++)
            k = i;
    return k;
}

function fill(lines, line, pos, length) {
    if (!lines || line < 0 || line >= lines.length)
        return 0;
    const t = lines[line].t;
    const end = line + 1 < lines.length ? lines[line + 1].t : (Number(length) || t);
    return Math.max(0, Math.min(1, (pos - t) / Math.max(1, (end - t) * 0.86)));
}
