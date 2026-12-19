.pragma library
.import "CameraMath.js" as Camera
.import "CollisionMath.js" as Collision
.import "TrackGeometry.js" as Track

// Shared with the home-view workspace monitor. Only the overview has a
// clearing here: in inspection or tracking the road crosses this rectangle.
const workspace = {x:978,y:594,width:304,height:192};

function reserves(compact, showWorkspace) {
    if (compact) return [{x:710,y:482,width:180,height:116}];
    const panels = [{x:664,y:420,width:272,height:240}, {x:32,y:784,width:320,height:228},
            {x:1600,y:812,width:280,height:198}, {x:44,y:103,width:292,height:199},
            {x:44,y:318,width:292,height:76}, {x:44,y:410,width:292,height:168}];
    if (showWorkspace) panels.push(workspace);
    return panels;
}

function fits(box, occupied) {
    if (box.x < 10 || box.x + box.width > 1910 || box.y < 55 || box.y + box.height > 1021)
        return false;
    for (const other of occupied)
        if (Collision.overlaps(box, other, 4)) return false;
    return true;
}

// Only recompute the static lettering on camera changes, not every lap tick.
function labels(points, anchors, angle, zoom, compact) {
    if (!points.length || !zoom) return [];
    const taken = reserves(compact,angle === -5);
    const result = [];
    for (const a of anchors.slice().sort((a,b) => b.priority-a.priority)) {
        if (compact && a.priority < 3) continue;
        const p = Camera.project(Track.atDistance(points, a.progress), angle, zoom);
        const text = compact ? "" : a.text;
        const width = Math.max(30, text.length*7.65);
        const height = a.priority === 3 && text ? 32 : 17;
        const k = compact ? .62 : 1;
        for (const [sx,sy] of [[1,1],[1,-1],[-1,1],[-1,-1]]) {
            const dx = a.offsetX*sx*k, dy = a.offsetY*sy*k;
            const box = {x:p.x+dx+(dx<0 ? -16-width : 16),y:p.y+dy-9,width,height};
            if (!fits(box,taken)) continue;
            taken.push(box);
            result.push({id:a.id, priority:a.priority, text, dx, dy, anchor:p, box});
            break;
        }
    }
    return result;
}

const offsets = [[0,-1],[0,1],[1,-1],[-1,-1],[1,1],[-1,1],[1,0],[-1,0]];

// tier 0: full surname, clear of panels and cars. tier 1: three letters.
// tier 2: may touch other cars. tier 3: screen bounds only — the selected
// tag must exist, so this is the last resort for corner cases.
function placeTag(car, occupied, cars, tier) {
    const large = car.selected && car.scale > 2.7;
    const surname = car.driver.split(" ").pop();
    const name = (tier >= 1 ? surname.slice(0,3) : large ? car.driver : surname).toUpperCase();
    const height = large ? 42 : car.selected ? 29 : 24;
    const width = height + 19 + (car.number.length + name.length) * (large ? 11 : car.selected ? 8 : 7);
    const reach = Math.max(27,20*car.scale + 9);
    for (const [dx,dy] of offsets) {
        const box = {x:Math.round(car.x+dx*(reach+width/2)-width/2),
                     y:Math.round(car.y+dy*(reach+height/2)-height/2),width,height,name};
        if (tier < 3 && !fits(box,occupied)) continue;
        if (tier < 2 && cars.some(c => Collision.circleRectClearance(c,Math.max(21,c.scale*18),box) < 0)) continue;
        if (tier === 3 && !fits(box,[])) continue;
        return box;
    }
    return null;
}

function grid(rows, slots, points, clock, angle, zoom, selected, compact, labels, shift, focusAmount) {
    if (!zoom || !points.length) return [];
    const cars = [];
    const size = compact ? Camera.clamp(zoom/1.10,.625,1) : 1;
    for (const row of rows) {
        const slot = slots.indexOf(row.id);
        if (slot < 0) continue;
        const point = Track.atTime(points,clock + slot/12);
        const p = Camera.project(point,angle,zoom);
        const chosen = row.id === selected;
        const scale = chosen ? size + (6.25-size)*focusAmount : size + 1.5*focusAmount;
        cars.push({x:p.x+shift.x,y:p.y+shift.y,id:row.id,number:row.number,slot,point,
                   driver:row.driver || "", iconUrl:row.iconUrl || "", appName:row.name,
                   heading:point.heading*180/Math.PI+angle,scale,selected:chosen});
    }
    // Annotations already yield to overlapping car tags in CircuitAnnotations.
    const occupied = reserves(compact,angle === -5 && !focusAmount);
    const focus = cars.find(c => c.selected);
    if (focus) {
        focus.tag = placeTag(focus,occupied,cars,0) || placeTag(focus,occupied,cars,1) ||
                    placeTag(focus,occupied,cars,2) || placeTag(focus,occupied,cars,3);
        if (focus.tag) occupied.push(focus.tag);
    }
    for (const car of cars) {
        if (car.selected) continue;
        if (car.x < 0 || car.x > 1920 || car.y < 44 || car.y > 1032) continue;
        if (cars.some(c => c!==car && Math.hypot(c.x-car.x,c.y-car.y) < 36*size))
            car.scale = .625;
        car.tag = placeTag(car,occupied,cars,0) || placeTag(car,occupied,cars,1);
        if (car.tag) occupied.push(car.tag);
    }
    return cars;
}

function obscured(box, cars) {
    for (const car of cars)
        if (Collision.circleRectClearance(car,22,box)<0 || (car.tag && Collision.overlaps(car.tag,box,2)))
            return true;
    return false;
}

function connected(tick, car, cars, labels, showWorkspace) {
    if (!car || car.x <= tick.x+24 || Math.hypot(car.x-tick.x,car.y-tick.y)>260) return false;
    if (showWorkspace && Collision.segmentToRectDistance(tick,car,workspace)<2) return false;
    for (const c of cars) {
        if (c !== car && Collision.segmentCircleClearance(tick,car,c,20) < 0) return false;
        if (c.tag && Collision.segmentToRectDistance(tick,car,c.tag) < 2) return false;
    }
    return !labels.some(a => Collision.segmentToRectDistance(tick,car,a.box)<2);
}
