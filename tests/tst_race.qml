import QtQuick
import QtTest
import "../engine/GridLayout.js" as Layout
import "../engine/CollisionMath.js" as Collision

TestCase {
    name: "RaceEngine"

    property var points: [
        { x: 0, y: 0, progress: 0.0, heading: 0.0, timeFraction: 0.0 },
        { x: 100, y: 0, progress: 0.25, heading: 1.571, timeFraction: 0.25 },
        { x: 100, y: 100, progress: 0.5, heading: 3.142, timeFraction: 0.5 },
        { x: 0, y: 100, progress: 0.75, heading: -1.571, timeFraction: 0.75 }
    ]

    function makeEngine() {
        const component = Qt.createComponent(Qt.resolvedUrl("../engine/RaceEngine.qml"));
        if (component.status !== Component.Ready)
            console.log("RaceEngine component error:", component.errorString());
        verify(component.status === Component.Ready);
        const engine = component.createObject(this);
        verify(engine !== null);
        engine.points = points;
        engine.active = true;
        return engine;
    }

    function test_frameRateIndependentClock() {
        const positions = [];
        for (const fps of [30, 60, 120]) {
            const engine = makeEngine();
            const steps = Math.round(fps * 35);
            for (let i = 0; i < steps; i++)
                engine.advance(1 / fps);
            positions.push(engine.positionForSlot(0));
            engine.destroy();
        }
        for (let k = 1; k < positions.length; k++) {
            verify(Math.abs(positions[k].x - positions[0].x) < 0.01);
            verify(Math.abs(positions[k].y - positions[0].y) < 0.01);
        }
    }

    function test_hiddenClockDoesNotAdvance() {
        const engine = makeEngine();
        engine.active = false;
        engine.advance(5);
        compare(engine.clock, 0);
        compare(engine.tick, 0);
        engine.destroy();
    }

    function test_slotsSurviveFiltering() {
        const engine = makeEngine();
        engine.setActiveIds(["a", "b", "c"]);
        const slotB = engine.slotForId("b");
        verify(slotB >= 0);
        engine.setActiveIds(["b", "d"]);
        compare(engine.slotForId("b"), slotB);
        compare(engine.slotForId("a"), -1);
        verify(engine.slotForId("d") >= 0);
        engine.destroy();
    }

    function test_newIdsFillOpenSlotsEvenly() {
        const engine = makeEngine();
        engine.setActiveIds(["a", "b", "c"]);
        const slotsBefore = engine.slotIds.slice();
        engine.setActiveIds(["a", "b", "c", "d", "e"]);
        compare(engine.slotForId("a"), slotsBefore.indexOf("a"));
        compare(engine.slotForId("b"), slotsBefore.indexOf("b"));
        compare(engine.slotForId("c"), slotsBefore.indexOf("c"));
        // Even targets for five cars are slots 0,2,4,7,9; consecutive fill
        // would put the new cars in the gaps at 1 and 3 instead.
        verify(engine.slotForId("d") >= 6 && engine.slotForId("e") >= 8);
        engine.destroy();
    }

    function test_slotPhasesAreEvenAndStable() {
        const engine = makeEngine();
        compare(engine.timeForSlot(0), 0);
        verify(Math.abs(engine.timeForSlot(3) - 0.25) < 0.000001);
        verify(Math.abs(engine.timeForSlot(11) - 11 / 12) < 0.000001);
        engine.destroy();
    }

    function test_sparseGridAndStalls() {
        const engine = makeEngine();
        engine.setActiveIds(["a","b","c"]);
        compare(engine.slotForId("b"), 4);
        compare(engine.slotForId("c"), 8);
        engine.advance(.12);
        fuzzyCompare(engine.clock, .12 / 35, 1e-8);
        engine.advance(6);
        verify(engine.clock < .011);
        engine.destroy();
    }

    function test_driverAndLogoFollowCarAtEdges() {
        const row = {id:"obsidian",name:"Obsidian",number:"44",driver:"Lewis Hamilton",
                     iconUrl:Qt.resolvedUrl("../assets/cars/detail.svg").toString()};
        const component = Qt.createComponent(Qt.resolvedUrl("../circuit/RaceCar.qml"));
        verify(component.status === Component.Ready,component.errorString());
        // Actual left, right, top and bottom extrema of the home circuit,
        // plus both screen corners: the selected tag must always fit.
        for (const [x,y] of [[431,368],[1852,473],[1263,74],[1451,946],[1852,1000],[68,80],[1050,550]]) {
            const pose = Layout.grid([row],["obsidian"],points,0,0,1,"obsidian",false,[],
                                     {x:x-800,y:y-540},0)[0];
            compare(pose.driver,"Lewis Hamilton");
            compare(pose.iconUrl,row.iconUrl);
            verify(!!pose.tag);
            verify(pose.tag.x >= 10 && pose.tag.y >= 55 && pose.tag.x+pose.tag.width <= 1910 &&
                   pose.tag.y+pose.tag.height <= 1021);
            verify(Collision.circleRectClearance(pose,20,pose.tag)>=0);
            compare(Collision.hit([pose],pose.tag.x+6,pose.tag.y+6,""),row.id);
            const car = createTemporaryObject(component,this,{pose});
            const driver = findChild(car,"driver");
            // Full surname normally; three-letter fallback only at corners.
            verify(driver.text.toUpperCase().includes("HAM"));
            compare(driver.rotation,0);
            compare(findChild(car,"logo").source.toString(),row.iconUrl);
        }
    }

    function test_cardinalMarkerNoseAndNumber() {
        const c = Qt.createComponent(Qt.resolvedUrl("../circuit/RaceCar.qml"));
        verify(c.status === Component.Ready, c.errorString());
        const car = createTemporaryObject(c, this, {pose: {id:"zen",x:70,y:85,heading:0,number:"01",
            selected:true,scale:1,tag:{x:110,y:60,width:32,height:20}}});
        const sprite = findChild(car,"sprite");
        const label = findChild(car,"number");
        for (const [angle,x,y] of [[0,86,85],[90,70,101],[180,54,85],[270,70,69]]) {
            car.pose = Object.assign({}, car.pose, {heading:angle});
            const tip = sprite.mapToItem(this,32,7);
            fuzzyCompare(tip.x,x,.01);
            fuzzyCompare(tip.y,y,.01);
            compare(label.text,"01");
            compare(label.rotation,0);
        }
    }
}
