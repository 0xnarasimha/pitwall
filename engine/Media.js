.pragma library

// Player selection mirroring x-shell's Players service: the playing player
// wins, else the first controllable one, else none.
function choosePlayer(players) {
    if (!players || !players.length)
        return null;
    for (const player of players)
        if (player && player.isPlaying)
            return player;
    for (const player of players)
        if (player && player.canControl)
            return player;
    return null;
}
