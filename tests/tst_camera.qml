import QtQuick
import QtTest
import "../engine/CameraMath.js" as Camera
import "../engine/CollisionMath.js" as Collision

TestCase {
    name: "CameraMath"

    property var square: [
        { x: -100, y: -100 }, { x: 100, y: -100 },
        { x: 100, y: 100 }, { x: -100, y: 100 }
    ]

    function test_wrapDegrees() {
        compare(Camera.wrapDegrees(190), -170);
        compare(Camera.wrapDegrees(-190), 170);
        compare(Camera.wrapDegrees(360), 0);
        compare(Camera.wrapDegrees(-5), -5);
    }

    function test_projectPivotAndCardinal() {
        const origin = Camera.project({ x: 0, y: 0 }, 37, 1.5);
        compare(origin.x, 800);
        compare(origin.y, 540);
        const east = Camera.project({ x: 100, y: 0 }, 0, 1);
        compare(east.x, 900);
        compare(east.y, 540);
        const south = Camera.project({ x: 0, y: 100 }, 0, 1);
        compare(south.x, 800);
        compare(south.y, 640);
        const rotated90 = Camera.project({ x: 100, y: 0 }, 90, 1);
        verify(Math.abs(rotated90.x - 800) < 0.001);
        verify(Math.abs(rotated90.y - 640) < 0.001);
    }

    function test_fitSquareAtZero() {
        // Left budget 732/100=7.32, right 1052/100=10.52, vertical 472/100=4.72.
        compare(Camera.fit(square, 0), 4.72);
        const p = Camera.project({ x: 100, y: 100 }, 0, Camera.fit(square, 0));
        verify(p.x <= 1920 - 68 + 0.001);
        verify(p.y <= 1080 - 68 + 0.001);
    }

    function test_worldRegistersTextureWithProjectedPositions() {
        const component = Qt.createComponent(Qt.resolvedUrl("../circuit/CircuitWorld.qml"));
        verify(component.status === Component.Ready, component.errorString());
        const world = createTemporaryObject(component, this, {points: square, angle: -5, annotations: []});
        verify(world !== null);
        const art = findChild(world, "siteTexture");
        verify(art !== null);
        tryCompare(art, "status", Image.Ready);
        for (const angle of [-90, -5, 0, 90]) {
            world.angle = angle;
            // Local origin and the sample 100 metres to the east, measured
            // in the authored viewBox rather than the raster's 3x pixels.
            const pivot = art.mapToItem(world, 400, 470);
            fuzzyCompare(pivot.x, 800, .01);
            fuzzyCompare(pivot.y, 540, .01);
            const east = art.mapToItem(world, 500, 470);
            const expected = Camera.project(square[2], angle, Camera.fit(square, angle));
            const corner = art.mapToItem(world, 500, 570);
            fuzzyCompare(corner.x, expected.x, .01);
            fuzzyCompare(corner.y, expected.y, .01);
            if (angle === -90)
                fuzzyCompare(east.y, 68, .01);
            if (angle === -5)
                verify(east.y < 540 && east.x > 1200);
        }
    }

    function test_fitInvalid() {
        compare(Camera.fit([], 0), 0);
        compare(Camera.fit(null, 10), 0);
    }

    function test_normalTargetClamp() {
        compare(Camera.normalTargetAngle({ x: 100, y: 0 }, -5), 0);
        compare(Camera.normalTargetAngle({ x: -100, y: 0 }, -5), -15);
        compare(Camera.normalTargetAngle({ x: 0, y: -100 }, -5), 5);
    }

    function test_shortestDelta() {
        compare(Camera.shortestDeltaToAngle(179, -179), 2);
        compare(Camera.shortestDeltaToAngle(-179, 179), -2);
        compare(Camera.shortestDeltaToAngle(10, 40), 30);
    }

    function test_budgetsAndHitPriority() {
        const rect = {x: 0, y: 0, width: 20, height: 10};
        compare(Collision.segmentToRectDistance({x:-30,y:6},{x:40,y:6},rect),0);
        compare(Collision.segmentToRectDistance({x:-30,y:17},{x:40,y:17},rect),7);
        compare(Collision.circleRectClearance({x:23,y:14},4,rect),1);
        const cars = [{id:"first",x:12,y:10},{id:"selected",x:14,y:10}];
        compare(Collision.hit(cars, 13, 10, "selected"), "selected");
        compare(Collision.hit(cars, 12, 10, "selected"), "first");
        compare(Collision.hit(cars, 35, 10, "selected"), "");
    }
}
