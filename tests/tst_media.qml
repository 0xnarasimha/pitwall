import QtQuick
import QtTest
import "../engine/Media.js" as Media

TestCase {
    id: test
    name: "Media"
    when: windowShown
    visible: true
    width: 640
    height: 420

    function test_choosePlayer() {
        compare(Media.choosePlayer([]), null);
        const paused = {id: "paused", isPlaying: false, canControl: true};
        const playing = {id: "playing", isPlaying: true, canControl: true};
        const background = {id: "bg", isPlaying: false, canControl: false};
        compare(Media.choosePlayer([background, paused, playing]).id, "playing");
        compare(Media.choosePlayer([background, paused]).id, "paused");
        compare(Media.choosePlayer([background]), null);
        compare(Media.choosePlayer(null), null);
    }

    function test_plateControlsAndOpen() {
        const c = Qt.createComponent(Qt.resolvedUrl("../telemetry/MediaPlate.qml"));
        verify(c.status === Component.Ready, c.errorString());
        const calls = [];
        const plate = createTemporaryObject(c, this, {monitor: {
            hasPlayer: true, title: "Song One", artist: "The Band", artUrl: "",
            isPlaying: true, canToggle: true, canNext: false, canPrevious: true},
            spectrum: {bins: [], peaks: []}});
        plate.playPauseRequested.connect(() => calls.push("toggle"));
        plate.nextRequested.connect(() => calls.push("next"));
        plate.previousRequested.connect(() => calls.push("prev"));
        plate.openRequested.connect(() => calls.push("open"));
        compare(findChild(plate, "mediaTitle").text, "Song One");
        compare(findChild(plate, "mediaArtist").text, "The Band");
        compare(findChild(plate, "mediaPlay").text, "PAUSE");
        compare(findChild(plate, "mediaHeader").text, "NOW PLAYING");
        mouseClick(plate, 150, 140);
        mouseClick(plate, 240, 140);   // NEXT disabled: canNext false
        mouseClick(plate, 50, 140);
        mouseClick(plate, 240, 60);    // card body opens the full player
        compare(calls.join(","), "toggle,prev,open");
        plate.monitor = {hasPlayer: false, title: "", artist: "", artUrl: "",
                         isPlaying: false, canToggle: false, canNext: false, canPrevious: false};
        compare(findChild(plate, "mediaTitle").text, "Nothing playing");
        compare(findChild(plate, "mediaHeader").text, "MEDIA");
        calls.length = 0;
        mouseClick(plate, 150, 140);
        mouseClick(plate, 240, 60);
        compare(calls.length, 0);
    }

    // LyricView subscribes to lineChanged on its monitor.
    QtObject {
        id: lyricsMonitor
        property string state: "synced"
        property real pos: 65
        property int line: 1
        property real fill: 0.5
        property var lines: [{t: 0, text: "Intro"}, {t: 60, text: "Line two"}, {t: 120, text: "Line three"}]
        property string plain: ""
    }

    function test_lyricViewSeeksAndTransport() {
        const c = Qt.createComponent(Qt.resolvedUrl("../launcher/LyricView.qml"));
        verify(c.status === Component.Ready, c.errorString());
        const calls = [];
        const view = createTemporaryObject(c, this, {
            width: 1920, height: 1080,
            spectrum: {bins: [], peaks: []},
            monitor: {hasPlayer: true, title: "One Name", artist: "Anirudh Ravichander",
                      album: "Jailer", artUrl: "", isPlaying: true, canToggle: true,
                      canNext: true, canPrevious: true, canSeek: true, length: 200, position: 65},
            lyrics: lyricsMonitor});
        view.toggleRequested.connect(() => calls.push("toggle"));
        view.nextRequested.connect(() => calls.push("next"));
        view.previousRequested.connect(() => calls.push("prev"));
        view.seekRequested.connect(t => calls.push("seek:" + Math.round(t)));
        const bar = findChild(view, "seekBar");
        verify(bar !== null);
        mouseClick(bar, bar.width / 2, bar.height / 2);
        const row = findChild(view, "lyricLine1");
        verify(row !== null);
        mouseClick(row, 12, 12);
        mouseClick(findChild(view, "lyricPlay"), 10, 10);
        mouseClick(findChild(view, "lyricNext"), 10, 10);
        mouseClick(findChild(view, "lyricPrev"), 10, 10);
        compare(calls.join(","), "seek:100,seek:60,toggle,next,prev");
        compare(findChild(view, "lyricState").text, "LRCLIB · SYNCED · 3 LINES");
        lyricsMonitor.state = "none";
        lyricsMonitor.pos = 0;
        lyricsMonitor.line = -1;
        lyricsMonitor.fill = 0;
        lyricsMonitor.lines = [];
        compare(findChild(view, "lyricState").text, "LRCLIB · NOT FOUND");
        compare(findChild(view, "lyricEmpty").visible, true);
    }
}
