import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Spectrum.js" as Spectrum

// Live spectrum from cava (PulseAudio monitor input), mirroring x-shell's
// PitSpectrum: the process runs only while the monitor is active AND the
// player is actually playing, so nothing samples while hidden or paused.
// If cava is unavailable the process exits and bins stay empty (flat bars).
Scope {
    id: root
    required property bool active
    required property var player
    property var bins: []
    property var peaks: []

    Process {
        command: ["cava", "-p", Quickshell.shellDir + "/config/pit-radio.conf"]
        running: root.active && (root.player?.isPlaying ?? false)
        stdout: SplitParser {
            onRead: data => {
                const bins = Spectrum.parseFrame(data);
                if (!bins)
                    return;
                root.peaks = Spectrum.decayPeaks(root.peaks, bins);
                root.bins = bins;
            }
        }
        onExited: {
            root.peaks = [];
            root.bins = [];
        }
    }
}
