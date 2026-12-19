import QtQuick
import "../engine/Spectrum.js" as Spectrum

// Mirrored waveform visualiser: each cava band is drawn as a column
// centred on the midline (top and bottom halves mirror), with white peak
// ticks at the extremes — the oscilloscope/waveform look, driven by real
// audio levels. Colourful by user preference (hue sweep cyan to magenta
// across the band). `spectrum` is duck-typed ({bins, peaks}); empty bins
// draw the flat centre line so the instrument frame stays put when paused.
Canvas {
    id: root
    required property var spectrum
    readonly property int barCount: Spectrum.BAR_COUNT
    readonly property var bins: visible ? spectrum?.bins ?? [] : []
    readonly property var peaks: visible ? spectrum?.peaks ?? [] : []

    onBinsChanged: if (visible) requestPaint()
    onPeaksChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Component.onCompleted: if (visible) requestPaint()

    onPaint: {
        const c = getContext("2d");
        c.reset();
        const pitch = width / barCount;
        if (pitch <= 1 || height <= 4)
            return;
        const centre = height / 2;
        c.fillStyle = "#3a3a3a";
        c.fillRect(0, centre - 0.5, width, 1);
        for (let i = 0; i < barCount; i++) {
            const x = i * pitch;
            const half = Spectrum.waveHalf(bins[i] ?? 0, height);
            c.fillStyle = "hsl(" + Math.round(185 + 135 * i / Math.max(1, barCount - 1)) + ", 90%, 62%)";
            c.fillRect(x, centre - half, pitch * 0.67, Math.max(1, half * 2));
            const peak = peaks[i] ?? 0;
            if (peak > 2) {
                const ph = Spectrum.waveHalf(peak, height);
                c.fillStyle = "#fff";
                c.fillRect(x, centre - ph - 2, pitch * 0.67, 2);
                c.fillRect(x, centre + ph, pitch * 0.67, 2);
            }
        }
    }
}
