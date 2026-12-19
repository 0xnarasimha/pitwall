import QtQuick
import QtTest
import "../engine/Lyrics.js" as Lyrics

TestCase {
    name: "Lyrics"

    function test_parseSynced() {
        const lines = Lyrics.parse("[00:10.00] first\n[00:20.50] second\n[ti:Meta]\nnot timed\n[00:05.00][00:30.00] repeated");
        compare(lines.length, 4);
        compare(lines[0].t, 5);
        compare(lines[0].text, "repeated");
        compare(lines[1].t, 10);
        compare(lines[1].text, "first");
        compare(lines[2].t, 20.5);
        compare(lines[3].t, 30);
        compare(lines[3].text, "repeated");
        compare(Lyrics.parse("").length, 0);
        compare(Lyrics.parse("[ti:Only meta]").length, 0);
    }

    function test_indexAtAndFill() {
        const lines = [{t: 10, text: "a"}, {t: 20, text: "b"}, {t: 40, text: "c"}];
        compare(Lyrics.indexAt(lines, 0), -1);
        compare(Lyrics.indexAt(lines, 10), 0);
        compare(Lyrics.indexAt(lines, 19.9), 0);
        compare(Lyrics.indexAt(lines, 20), 1);
        compare(Lyrics.indexAt(lines, 999), 2);
        compare(Lyrics.indexAt([], 5), -1);
        compare(Lyrics.fill(lines, -1, 5, 100), 0);
        // 86% rule: line b spans 20..40, so full at 20+17.2=37.2
        verify(Math.abs(Lyrics.fill(lines, 1, 20, 100)) < 0.001);
        verify(Math.abs(Lyrics.fill(lines, 1, 37.2, 100) - 1) < 0.001);
        verify(Math.abs(Lyrics.fill(lines, 1, 28.6, 100) - 0.5) < 0.001);
        // Last line ends at track length: full at 40 + 60*0.86 = 91.6.
        verify(Math.abs(Lyrics.fill(lines, 2, 95, 100) - 1) < 0.001);
        verify(Lyrics.fill(lines, 2, 40, 100) < 0.5);
    }
}
