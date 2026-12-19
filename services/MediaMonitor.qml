import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../engine/Media.js" as Media

// MPRIS now-playing state, gated like the other monitors: while inactive
// no player list is bound and transport calls are no-ops. MPRIS itself is
// notify-only (no polling), so gating just drops the binding.
Scope {
    id: root
    required property bool active
    readonly property var players: active ? Mpris.players.values : []
    readonly property var player: Media.choosePlayer(players)
    readonly property bool hasPlayer: !!player
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string artUrl: player?.trackArtUrl ?? ""
    readonly property bool isPlaying: !!player?.isPlaying
    readonly property bool canToggle: !!player?.canTogglePlaying
    readonly property bool canNext: !!player?.canGoNext
    readonly property bool canPrevious: !!player?.canGoPrevious
    readonly property string album: player?.trackAlbum ?? ""
    readonly property string identity: player?.identity ?? ""
    readonly property real length: player?.length ?? 0
    readonly property bool canSeek: !!player?.canSeek
    // Quickshell extrapolates the MPRIS position between reports.
    readonly property real position: player?.position ?? 0

    function toggle() {
        if (player && player.canTogglePlaying)
            player.togglePlaying();
    }
    function next() {
        if (player && player.canGoNext)
            player.next();
    }
    function previous() {
        if (player && player.canGoPrevious)
            player.previous();
    }
    function seek(t) {
        if (!player || !player.canSeek)
            return;
        let target = Number(t);
        if (!isFinite(target))
            return;
        target = Math.max(0, target);
        const len = Number(player.length) || 0;
        if (len > 0)
            target = Math.min(target, Math.max(0, len - 1));
        player.position = target;
    }
}
