.pragma library

// Pure cava frame handling, mirroring x-shell's PitSpectrum/RadioBanks
// constants: 64 ASCII bins (ascii_max_range 100), peaks fall 2 per frame,
// bar height is pow(v/72, 0.72) of the available height.

const BAR_COUNT = 64;
const RANGE = 72;

function parseFrame(data) {
    if (data === null || data === undefined)
        return null;
    const bins = String(data).trim().split(";").slice(0, BAR_COUNT).map(Number);
    if (bins.length !== BAR_COUNT || !bins.every(Number.isFinite))
        return null;
    return bins;
}

function decayPeaks(peaks, bins) {
    const previous = peaks || [];
    return bins.map((v, i) => Math.max(v, (previous[i] ?? 0) - 2));
}

function barHeight(value, height) {
    const raw = Math.max(0, Math.min(1, (Number(value) || 0) / RANGE));
    return Math.max(1, Math.pow(raw, 0.72) * (Math.max(3, Number(height) || 3) - 3));
}

// Half-height of one mirrored waveform column: same curve as barHeight
// but over half the widget height (the waveform mirrors around centre).
function waveHalf(value, height) {
    const raw = Math.max(0, Math.min(1, (Number(value) || 0) / RANGE));
    return Math.pow(raw, 0.72) * Math.max(0, Number(height) / 2 - 1);
}

function peakTop(value, height) {
    const raw = Math.max(0, Math.min(1, (Number(value) || 0) / RANGE));
    return Math.pow(raw, 0.72) * (Math.max(3, Number(height) || 3) - 3);
}
