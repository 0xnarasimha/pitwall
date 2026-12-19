import QtQuick
import QtTest
import "../engine/TrackGeometry.js" as Track

TestCase {
    name: "TrackGeometry"

    // Synthetic square lap: headings wrap from +170deg back to -170deg at the seam.
    property var points: [
        { x: 0, y: 0, progress: 0.0, heading: 2.967, timeFraction: 0.0 },
        { x: 100, y: 0, progress: 0.25, heading: 1.571, timeFraction: 0.25 },
        { x: 100, y: 100, progress: 0.5, heading: 0.0, timeFraction: 0.5 },
        { x: 0, y: 100, progress: 0.75, heading: -1.571, timeFraction: 0.75 },
        { x: -100, y: 50, progress: 0.99, heading: -3.054, timeFraction: 0.99 }
    ]

    function test_atDistanceInterpolation() {
        const mid = Track.atDistance(points, 0.3);
        compare(mid.x, 100);
        compare(mid.y, 50);
        compare(Track.atDistance(points, -0.25).x, Track.atDistance(points, 0.75).x);
        compare(Track.atDistance(points, 1.0).x, Track.atDistance(points, 0.0).x);
    }

    function test_atTimeSeamAndWrap() {
        const start = Track.atTime(points, 0.0);
        const wrapped = Track.atTime(points, 1.0);
        compare(start.x, wrapped.x);
        compare(start.y, wrapped.y);
        const mid = Track.atTime(points, 0.375);
        compare(mid.x, 100);
        compare(mid.y, 50);
        const neg = Track.atTime(points, -0.5);
        compare(neg.x, 100);
        compare(neg.y, 100);
    }

    function test_shortestHeadingAcrossSeam() {
        // Between last point (-175deg) and first (+170deg) the short way is
        // 15deg across the seam, not 345deg the long way round.
        const p = Track.atTime(points, 0.995);
        const deg = p.heading * 180 / Math.PI;
        verify(deg > 170 || deg < -170);
        verify(Math.abs(deg) < 180);
    }

    function test_realSeamSampleValues() {
        const real = [
            { x: 32.82774100233528, y: -253.60652456034464, progress: 0.0, heading: 2.8941483381323034, timeFraction: 0.0 },
            { x: 30.79324666283682, y: -253.09212765866087, progress: 0.00048828125, heading: 2.8937441523897243, timeFraction: 0.0004674797945628926 },
            { x: 34.862444423174, y: -254.12009398815144, progress: 0.99951171875, heading: 2.8945525238748813, timeFraction: 0.9995325202009661 }
        ];
        const atStart = Track.atTime(real, 0.0);
        verify(Math.abs(atStart.x - 32.82774100233528) < 0.001);
        verify(Math.abs(atStart.y + 253.60652456034464) < 0.001);
        const tel = Track.atTime(real, 1.0);
        verify(Math.abs(tel.x - atStart.x) < 0.001);
    }

    function test_emptyGuard() {
        compare(Track.atDistance([], 0.5).x, 0);
        compare(Track.atTime(null, 0.5).y, 0);
    }

    function test_northSeam() {
        const around = [{x: 10, y: 0, heading: 359*Math.PI/180, timeFraction: 0, progress: 0},
                        {x: 20, y: 0, heading: Math.PI/180, timeFraction: .5, progress: .5}];
        fuzzyCompare(Track.atTime(around, .25).heading, 0, .0001);
        compare(Track.atDistance(around, .75).x, 15);
    }
}
