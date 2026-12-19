import QtQuick
import QtTest
import "../engine/Selection.js" as Selection

TestCase {
    name: "Selection"

    property var rows: []

    function init() {
        rows = [];
        for (let i = 0; i < 15; i++)
            rows.push({ id: "app-" + i + ".desktop", name: "App " + i });
    }

    function test_indexingAndClamping() {
        compare(Selection.indexForId(rows, "app-12.desktop"), 12);
        compare(Selection.indexForId(rows, "missing.desktop"), -1);
        compare(Selection.clampIndex(rows, -8), 0);
        compare(Selection.clampIndex(rows, 99), 14);
        compare(Selection.clampIndex([], 3), -1);
        compare(Selection.selectionForIndex([], 0).id, "");
    }

    function test_movement() {
        compare(Selection.move(rows, 4, 1).index, 5);
        compare(Selection.move(rows, 0, -1).index, 0);
        compare(Selection.move(rows, 14, 1).index, 14);
        compare(Selection.moveById(rows, "app-11.desktop", 1).id, "app-12.desktop");
    }

    function test_pagingAndTowerWindow() {
        compare(Selection.pageForIndex(11, 12), 0);
        compare(Selection.pageForIndex(12, 12), 1);
        compare(Selection.pageStart(12, 12), 12);
        compare(Selection.windowStart(0, 15, 5, 0), 0);
        compare(Selection.windowStart(4, 15, 5, 0), 0);
        compare(Selection.windowStart(5, 15, 5, 0), 1);
        compare(Selection.windowStart(14, 15, 5, 1), 10);
        compare(Selection.windowStart(2, 3, 5, 0), 0);
    }

    function test_refreshSelection() {
        compare(Selection.selectAfterRefresh(rows, "app-7.desktop", 0), 7);
        compare(Selection.selectAfterRefresh(rows, "removed.desktop", 99), 14);
        compare(Selection.selectAfterRefresh([], "removed.desktop", 0), -1);
    }
}
