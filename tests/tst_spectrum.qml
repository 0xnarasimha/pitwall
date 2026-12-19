import QtQuick
import QtTest
import "../engine/Spectrum.js" as Spectrum

TestCase {
    id: test
    name: "Spectrum"
    when: windowShown
    visible: true
    width: 640
    height: 420

    function test_parseFrame() {
        const good = Array.from({length: 64}, (_, i) => i).join(";");
        const bins = Spectrum.parseFrame(good + "\n");
        compare(bins.length, 64);
        compare(bins[0], 0);
        compare(bins[63], 63);
        compare(Spectrum.parseFrame("1;2;3"), null);
        compare(Spectrum.parseFrame(Array(64).fill("x").join(";")), null);
        compare(Spectrum.parseFrame(Array(32).fill("1").join(";")), null);
        compare(Spectrum.parseFrame(""), null);
        compare(Spectrum.parseFrame(null), null);
    }

    function test_decayPeaks() {
        const peaks = Spectrum.decayPeaks([10, 3], [4, 9]);
        compare(peaks[0], 8);
        compare(peaks[1], 9);
        compare(Spectrum.decayPeaks([], [5]).join(","), "5");
    }

    function test_barHeight() {
        compare(Spectrum.barHeight(0, 42), 1);
        verify(Math.abs(Spectrum.barHeight(72, 42) - 39) < 0.001);
        verify(Spectrum.barHeight(200, 42) > Spectrum.barHeight(36, 42));
        verify(Spectrum.barHeight(36, 42) > 1);
    }

    function test_waveHalf() {
        compare(Spectrum.waveHalf(0, 42), 0);
        verify(Math.abs(Spectrum.waveHalf(72, 42) - 20) < 0.001);
        verify(Spectrum.waveHalf(36, 42) > 0 && Spectrum.waveHalf(36, 42) < 20);
        verify(Spectrum.waveHalf(500, 42) <= 20);
    }

    function test_waveformSmoke() {
        const c = Qt.createComponent(Qt.resolvedUrl("../telemetry/Waveform.qml"));
        verify(c.status === Component.Ready, c.errorString());
        const bins = Array.from({length: 64}, (_, i) => i);
        const wave = createTemporaryObject(c, this, {
            width: 460, height: 42,
            spectrum: {bins: bins, peaks: bins}});
        compare(wave.barCount, 64);
        compare(wave.bins.length, 64);
        wave.visible = false;
        compare(wave.bins.length, 0);
        compare(wave.peaks.length, 0);
        wave.visible = true;
        compare(wave.bins.length, 64);
        wave.spectrum = {bins: [], peaks: []};
        compare(wave.bins.length, 0);
    }
}
