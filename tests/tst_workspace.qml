import QtQuick
import QtTest
import "../engine/Workspace.js" as Workspace

TestCase {
    name: "Workspace"

    function test_currentWindowsOnly() {
        const monitor = {x:-1920,y:0,activeWorkspace:{id:7}};
        const rect = {at:[-1900,20],size:[920,1040],workspace:{id:7},focusHistoryID:3};
        const left = {lastIpcObject:rect};
        const right = {lastIpcObject:Object.assign({},rect,{at:[-960,20],focusHistoryID:0})};
        const floating = {lastIpcObject:Object.assign({},rect,{at:[-1450,320],floating:true})};
        const windows = [left,right,floating,
            {lastIpcObject:Object.assign({},rect,{hidden:true})},
            {lastIpcObject:Object.assign({},rect,{workspace:{id:8}})},
            {lastIpcObject:Object.assign({},rect,{size:[0,0]})}, {}];
        const tiles = Workspace.tiles(windows,monitor);
        compare(tiles.length,3);
        compare(tiles[0].x,20);
        compare(tiles[1].x,960);
        compare(tiles[1].width,920);
        compare(tiles[1].height,1040);
        verify(tiles[2].z > tiles[1].z && tiles[1].z > tiles[0].z);
        compare(Workspace.tiles(windows,null).length,0);
        compare(Workspace.tiles(windows,{activeWorkspace:null}).length,0);
        // Hyprland drops activeWorkspace to null on some focus transitions;
        // the preview holds the last known workspace instead of blanking.
        const held = Workspace.effectiveMonitor({x:-1920,y:0,width:1920,height:1080,activeWorkspace:null},{id:7});
        compare(Workspace.tiles(windows,held).length,3);
        compare(Workspace.effectiveMonitor({activeWorkspace:{id:9}},{id:7}).activeWorkspace.id,9);
        compare(Workspace.effectiveMonitor(null,{id:7}),null);
        compare(Workspace.tiles(windows,Workspace.effectiveMonitor({x:-1920,y:0,activeWorkspace:null},null)).length,0);
    }
}
