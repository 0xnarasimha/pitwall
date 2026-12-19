import QtQuick
import QtTest

TestCase {
    id: test
    name: "Launcher"
    when: windowShown
    visible: true
    width: 640
    height: 420

    property var calls: []
    property var catalog: []
    property var controller

    function componentFor(name) {
        const c = Qt.createComponent(Qt.resolvedUrl("../" + name + ".qml"));
        verify(c.status === Component.Ready, c.errorString());
        return c;
    }

    function init() {
        calls = [];
        catalog = Array.from({length: 17}, (_, i) => ({
            id: "id" + i, name: "Editor " + String(i).padStart(2, "0"), number: String(i+1),
            actions: i === 1 ? [{id:"new",name:"New window"}] : []
        }));
        controller = createTemporaryObject(componentFor("engine/BrowseModel"), this, {
            rows: catalog,
            dispatch: (id, action) => { calls.push([id,action]); return id !== "id2"; }
        });
        controller.begin();
    }

    function test_pageBoundaryAndReorder() {
        controller.move(12);
        compare(controller.page,1);
        compare(controller.pageRows[0].id, "id12");
        compare(controller.visibleRows[0].id, "id12");
        controller.rows = catalog.map(a => Object.assign({}, a, {pinned:a.id==="id12"}));
        compare(controller.selectedId,"id12");
        compare(controller.page,0);
        controller.rows = [];
        compare(controller.selectedId,"");
        controller.activateSelected();
        compare(calls.length,0);
    }

    function test_actionsAndDuplicateDispatch() {
        controller.toggleActions();
        controller.activateSelected();
        compare(calls.length,0);
        controller.toggleActions();
        controller.setQuery("Editor 01");
        controller.toggleActions();
        controller.activateSelected();
        controller.activateSelected();
        compare(calls.length,1);
        compare(calls[0][0],"id1");
        compare(calls[0][1],"new");
        verify(!controller.opened);
        controller.begin();
        compare(controller.query,"");
    }

    function test_staleAndInvalid() {
        controller.activate("id14");
        controller.activate("");
        compare(calls.length,0);
        controller.move(2);
        controller.activateSelected();
        verify(controller.opened && controller.error.length > 0);
        controller.setQuery("no match");
        controller.activateSelected();
        compare(calls.length,1);
        controller.setQuery("Editor 01");
        controller.activateSelected();
        compare(calls.length,2);
        compare(calls[1][0],"id1");
    }

    function test_keyboardInRealTower() {
        const tower = createTemporaryObject(componentFor("launcher/ControlTower"), this, {
            controller:controller, compact:false
        });
        tower.focusInput();
        verify(tower.height <= 112, "App suggestions must not occupy the search tower");
        compare(tower.displayed.length,0);
        keyClick(Qt.Key_Down);
        compare(controller.selectedId,"id1");
        keyClick(Qt.Key_Tab);
        verify(controller.actionMode);
        compare(tower.displayed.length,1);
        keyClick(Qt.Key_Tab);
        keyClick(Qt.Key_0);
        keyClick(Qt.Key_4);
        compare(controller.query,"04");
        compare(controller.selectedId,"id4");
        keyClick(Qt.Key_Return);
        compare(calls.length,1);
        compare(calls[0][0],"id4");
        tower.destroy();
        wait(0);
    }

    function test_zoomWhenTopResultDoesNotChange() {
        const view = createTemporaryObject(componentFor("circuit/CameraController"), this,
            {controller:controller, active:true, selectedPoint:{x:80,y:-90}});
        compare(controller.selectedId,"id0");
        controller.setQuery("Editor 00");
        compare(controller.selectedId,"id0");
        tryCompare(view,"focusAmount",1,600);
        controller.setQuery("");
        tryCompare(view,"focusAmount",0,600);
        controller.move(1);
        tryCompare(view,"focusAmount",1,600);
        controller.home();
        tryCompare(view,"focusAmount",0,600);
        controller.setQuery("zzz");
        compare(view.focusAmount,0);
        view.destroy();
        wait(0);
    }

    function test_clickThroughInstrument() {
        const layer = createTemporaryObject(componentFor("circuit/GridInput"), this,
            {controller:controller, width:400, height:300, cars:[{id:"id1",x:60,y:120,scale:2.5}]});
        const plate = createTemporaryObject(componentFor("launcher/ControlTower"), this,
            {controller:controller,compact:false,x:40,y:110});
        mouseClick(this,60,120);
        compare(calls.length,0);
        verify(controller.opened);
        plate.destroy();
        wait(0);
        mouseClick(layer,60,120);
        compare(calls.length,1);
    }

    function test_actionsLeaveZoomAndReturn() {
        controller.setQuery("Editor 01");
        verify(controller.following);
        controller.toggleActions();
        verify(controller.actionMode);
        verify(!controller.following);
        controller.toggleActions();
        verify(!controller.actionMode);
        verify(controller.following);
        compare(controller.selectedId, "id1");
        compare(controller.query, "Editor 01");
    }

    function test_lyricKeyboard() {
        const tower = createTemporaryObject(componentFor("launcher/ControlTower"), this,
            {controller:controller, compact:false});
        tower.focusInput();
        let toggles = 0;
        const seeks = [];
        controller.lyricToggle.connect(() => ++toggles);
        controller.lyricSeek.connect(d => seeks.push(d));
        controller.lyricMode = true;
        keyClick(Qt.Key_Space);
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Left);
        keyClick(Qt.Key_A);
        compare(controller.query, "");
        compare(toggles, 1);
        compare(seeks.join(","), "5,-5");
        keyClick(Qt.Key_Escape);
        verify(!controller.lyricMode);
        verify(controller.opened);
        tower.destroy();
        wait(0);
    }

    function test_shiftLeftKeepsSearchAndActionsAvailable() {
        const tower = createTemporaryObject(componentFor("launcher/ControlTower"), this,
            {controller:controller, compact:false});
        tower.focusInput();
        keyClick(Qt.Key_Left, Qt.ShiftModifier);
        keyClick(Qt.Key_Down);
        compare(controller.selectedId, "id1");
        keyClick(Qt.Key_Tab);
        verify(controller.actionMode && tower.inputFocused);
        compare(tower.displayed.length, 1);
        keyClick(Qt.Key_Backtab);
        verify(!controller.actionMode);
        keyClick(Qt.Key_Escape);
        verify(!controller.opened);
        compare(calls.length, 0);
        tower.destroy();
        wait(0);
    }

    function test_closeResetsLyricsAndQuery() {
        controller.setQuery("Editor 01");
        controller.openLyrics();
        verify(controller.lyricMode);
        controller.close();
        controller.begin();
        verify(!controller.lyricMode && !controller.following);
        compare(controller.query, "");
    }

    function test_movingTapAndDrag() {
        const layer = createTemporaryObject(componentFor("circuit/GridInput"), this,
            {controller:controller, width:400, height:300, cars:[{id:"id1",x:20,y:30}]});
        verify(layer !== null);
        verify(layer.visible, "Grid must be visible for Qt mouse events");
        mousePress(layer,20,30);
        compare(layer.tapped,"id1");
        mouseMove(layer,55,30);
        mouseRelease(layer,20,30);
        compare(calls.length,0);
        mousePress(layer,20,30);
        layer.cars = [{id:"id0",x:20,y:30},{id:"id1",x:70,y:40}];
        mouseRelease(layer,20,30);
        compare(calls.length,1);
        compare(calls[0][0],"id1");
    }

    function test_reopenAndKeyboardShortcuts() {
        const tower = createTemporaryObject(componentFor("launcher/ControlTower"), this,
            {controller:controller, compact:false});
        tower.focusInput();
        keyClick(Qt.Key_0);
        keyClick(Qt.Key_5);
        keyClick(Qt.Key_Left);
        keyClick(Qt.Key_Backspace);
        compare(controller.query,"5");
        keyClick(Qt.Key_Escape);
        verify(!controller.opened);
        controller.begin();
        tower.focusInput();
        compare(findChild(tower,"query").text,"");
        keyClick(Qt.Key_PageDown);
        keyClick(Qt.Key_2, Qt.AltModifier);
        compare(calls.length,1);
        compare(calls[0][0],"id13");
        verify(!controller.opened);
        tower.destroy();
        wait(0);
    }

    function test_wheelSelectionAndActions() {
        const layer = createTemporaryObject(componentFor("circuit/GridInput"), this,
            {controller:controller, width:400, height:300, cars:[]});
        mouseWheel(layer,40,50,0,-120);
        compare(controller.selectedId,"id1");
        controller.toggleActions();
        mouseWheel(layer,40,50,0,-120);
        compare(controller.selectedId,"id1");
        compare(controller.actionIndex,0);
        controller.toggleActions();
        mouseWheel(layer,40,50,0,120);
        compare(controller.selectedId,"id0");
    }

    function test_settingsShortcutOnlyWithEmptySearch() {
        const tower = createTemporaryObject(componentFor("launcher/ControlTower"), this,
            {controller:controller, compact:false});
        const requests = [];
        controller.stationRequested.connect(view => requests.push(view));
        tower.focusInput();
        keyClick(Qt.Key_Left, Qt.ShiftModifier);
        compare(requests.length,0);
        keyClick(Qt.Key_Right, Qt.ShiftModifier);
        compare(requests.join(","),"settings");
        keyClick(Qt.Key_E);
        keyClick(Qt.Key_Left, Qt.ShiftModifier);
        compare(findChild(tower,"query").selectedText,"e");
        keyClick(Qt.Key_Right, Qt.ShiftModifier);
        compare(requests.length,1);
        compare(calls.length,0);
        tower.destroy();
        wait(0);
    }

    function test_rapidNavigationAndReset() {
        const view = createTemporaryObject(componentFor("circuit/CameraController"), this,
            {controller:controller, active:true, selectedPoint:{x:0,y:-1}});
        verify(view !== null);
        for (let i=0; i<20; ++i) controller.move(1);
        compare(controller.selectedId,"id16");
        tryCompare(view,"angle",5,800);
        controller.rotate(17);
        controller.rotate(2);
        verify(controller.inspectMode);
        tryCompare(view,"angle",195,800);
        controller.home();
        verify(controller.inspectMode);
        tryCompare(controller,"inspectMode",false,800);
        compare(view.angle,-5);
        controller.toggleActions();
        controller.rotate(1);
        verify(!controller.inspectMode);
        view.destroy();
        wait(0);
    }
}
