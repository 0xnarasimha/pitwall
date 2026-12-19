import QtQuick
import "TrackGeometry.js" as Track

// Shared lap clock and stable car slots (A4).  One FrameAnimation drives the
// clock while active; advance() is the pure, testable core and uses elapsed
// seconds, never frame counts.  Nothing advances while inactive.
QtObject {
    id: root

    property var points: []
    property bool active: false
    property real clock: 0
    property int tick: 0
    readonly property int lapDurationSec: 35
    readonly property int slotCount: 12
    property var slotIds: [null, null, null, null, null, null,
                           null, null, null, null, null, null]

    function frac(value) {
        var v = Number(value) % 1;
        return v < 0 ? v + 1 : v;
    }

    function advance(dtSec) {
        if (!active)
            return;
        var dt = Number(dtSec);
        if (!isFinite(dt) || dt < 0)
            return;
        if (dt > 0.25)
            dt = 0.25;
        clock = frac(clock + dt / lapDurationSec);
        tick++;
    }

    function setActiveIds(ids) {
        var wanted = (ids || []).slice(0, slotCount);
        var next = [null, null, null, null, null, null,
                    null, null, null, null, null, null];

        for (let slot = 0; slot < slotCount; slot++) {
            const existing = slotIds[slot];
            if (existing && wanted.indexOf(existing) >= 0)
                next[slot] = existing;
        }
        // New entries take the free slot nearest their even share of the
        // grid, whether or not any previous cars survive the filter.
        for (let w = 0; w < wanted.length; w++) {
            if (next.indexOf(wanted[w]) >= 0)
                continue;
            const start = Math.floor(w * slotCount / wanted.length);
            for (let i = 0; i < slotCount; i++) {
                const s = (start+i) % slotCount;
                if (!next[s]) {
                    next[s] = wanted[w];
                    break;
                }
            }
        }
        slotIds = next;
    }

    function slotForId(id) {
        return slotIds ? slotIds.indexOf(id) : -1;
    }

    function timeForSlot(slot) {
        return frac(clock + Number(slot) / slotCount);
    }

    function positionForSlot(slot) {
        return Track.atTime(points, timeForSlot(slot));
    }

    readonly property FrameAnimation frameClock: FrameAnimation {
        running: root.active && root.points.length > 0
        onTriggered: {
            if (currentFrame > 1)
                root.advance(frameTime);
        }
    }
}
