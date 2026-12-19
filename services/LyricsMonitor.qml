import QtQuick
import Quickshell
import "../engine/Lyrics.js" as Lrc

// Synced lyrics for the active player from LRCLIB, looked up by title,
// artist, album and length and cached per track for the session. Lookup
// sends that track metadata to lrclib.net and only runs while the lyric
// view is open (active); PITWALL_NO_LYRICS=1 turns it off. Behaviour
// mirrors x-shell's Lyrics service, reimplemented for PITWALL.
Scope {
    id: root
    required property bool active
    required property var player
    readonly property string key: player ? player.trackArtist + "|" + player.trackTitle : ""
    property var cache: ({})
    property string state: "idle"   // idle | loading | synced | plain | none | off
    property var lines: []          // [{t: seconds, text}]
    property string plain: ""
    property string loaded: ""
    property real pos: 0
    readonly property int line: Lrc.indexAt(lines, pos)
    readonly property real fill: Lrc.fill(lines, line, pos, player?.length ?? 0)

    onActiveChanged: {
        if (active)
            debounce.restart();
        else {
            state = "idle";
            lines = [];
            plain = "";
            pos = 0;
        }
    }
    onKeyChanged: if (active)
        debounce.restart()

    function apply(entry) {
        loaded = key;
        lines = entry.lines;
        plain = entry.plain;
        state = entry.lines.length ? "synced" : entry.plain ? "plain" : "none";
    }

    function fetch() {
        if (Quickshell.env("PITWALL_NO_LYRICS") === "1") {
            state = "off";
            lines = [];
            plain = "";
            return;
        }
        if (!player || !player.trackTitle) {
            state = "idle";
            lines = [];
            plain = "";
            return;
        }
        const k = key;
        if (cache[k]) {
            apply(cache[k]);
            return;
        }
        state = "loading";
        lines = [];
        plain = "";
        const q = ["track_name=" + encodeURIComponent(player.trackTitle),
                   "artist_name=" + encodeURIComponent(player.trackArtist)];
        if (player.trackAlbum)
            q.push("album_name=" + encodeURIComponent(player.trackAlbum));
        if (player.length > 0)
            q.push("duration=" + Math.round(player.length));
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let entry = { lines: [], plain: "" };
            if (xhr.status === 200) {
                try {
                    const doc = JSON.parse(xhr.responseText);
                    entry = { lines: doc.syncedLyrics ? Lrc.parse(doc.syncedLyrics) : [],
                              plain: doc.plainLyrics ?? "" };
                } catch (e) {
                    console.warn("Lyrics: bad response:", e);
                }
            }
            const copy = Object.assign({}, root.cache);
            copy[k] = entry;
            root.cache = copy;
            if (root.key === k && root.active)
                root.apply(entry);
        };
        xhr.open("GET", "https://lrclib.net/api/get?" + q.join("&"));
        xhr.setRequestHeader("User-Agent", "pitwall (quickshell)");
        xhr.send();
    }

    // MPRIS position is extrapolated by Quickshell between reports, so
    // reading it at 4 Hz is cheap and keeps the fill smooth.
    Timer {
        interval: 250
        running: root.active && (root.player?.isPlaying ?? false)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pos = root.player?.position ?? 0
    }
    Connections {
        target: root.player
        enabled: !!root.player
        function onPostTrackChanged() { root.pos = 0; }
    }
    Timer {
        id: debounce
        interval: 400
        onTriggered: root.fetch()
    }
}
