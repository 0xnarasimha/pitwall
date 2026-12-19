import QtQuick
import QtTest
import "../engine/Search.js" as Search

TestCase {
    name: "Search"

    property var rows: [
        { id: "zen.desktop", name: "Zen Browser", genericName: "Web Browser", comment: "Private browsing", keywords: ["internet", "web"], aliases: ["Zen"], pinned: true, uses: 12 },
        { id: "firefox.desktop", name: "Firefox", genericName: "Web Browser", comment: "Browse the web", keywords: ["internet", "browser"], aliases: [], pinned: false, uses: 20 },
        { id: "kitty.desktop", name: "Kitty", genericName: "Terminal", comment: "GPU terminal", keywords: ["shell", "terminal"], aliases: [], pinned: true, uses: 9 },
        { id: "notes-a.desktop", name: "Notes", genericName: "Text Editor", comment: "First notes app", keywords: ["write"], aliases: [], pinned: false, uses: 2 },
        { id: "notes-b.desktop", name: "Notes", genericName: "Text Editor", comment: "Second notes app", keywords: ["write"], aliases: [], pinned: false, uses: 7 },
        { id: "cafe.desktop", name: "Café Manager", genericName: "Business", comment: "Cafe records", keywords: ["coffee"], aliases: ["Cafe"], pinned: false, uses: 1 },
        { id: "special.desktop", name: "Special Only", genericName: "Utility", comment: "A secondary test row", keywords: ["needle"], aliases: [], pinned: false, uses: 0 }
    ]

    function ids(list) {
        return list.map(function (row) { return row.id; }).join(",");
    }

    function test_rankingTiers() {
        compare(ids(Search.rank(rows, "firefox")), "firefox.desktop");
        compare(Search.rank(rows, "zen")[0].id, "zen.desktop");
        compare(Search.rank(rows, "browser")[0].id, "zen.desktop");
        compare(Search.rank(rows, "needle")[0].id, "special.desktop");
        compare(Search.rank(rows, "cafe")[0].id, "cafe.desktop");
        verify(Search.rank(rows, "fxfx").length === 0);
    }

    function test_duplicateNamesKeepStableIds() {
        const ranked = Search.rank(rows, "notes");
        compare(ranked.length, 2);
        compare(ranked[0].id, "notes-b.desktop");
        compare(ranked[1].id, "notes-a.desktop");
    }

    function test_emptyQueryUsesPinsThenUses() {
        const ranked = Search.rank(rows, "");
        compare(ranked[0].id, "zen.desktop");
        compare(ranked[1].id, "kitty.desktop");
        compare(ranked[2].id, "firefox.desktop");
    }

    function test_inputIsNotMutated() {
        const before = ids(rows);
        Search.rank(rows, "notes");
        Search.rank(rows, "");
        compare(ids(rows), before);
    }

    function test_namesBeforeMetadata() {
        const choices = [{id:"field", name:"Other", genericName:"abc", pinned:true},
                         {id:"gaps", name:"A B C"}, {id:"word", name:"Go Abc"},
                         {id:"substring",name:"Xabc"}, {id:"alias",name:"Another", aliases:["abc"]},
                         {id:"prefix",name:"Abcd"}, {id:"name",name:"ABC"}];
        compare(ids(Search.rank(choices, "aBc")), "name,alias,prefix,word,substring,gaps,field");
    }
}
