import QtQuick
import QtTest
import "../engine/Catalog.js" as Catalog

TestCase {
    name: "Catalog"
    function test_driverIdentityAcrossPagesAndRestarts() {
        const state = Catalog.readState(null);
        const apps = ["kitty","obsidian","firefox","zen"].map(id=>({id,name:id}));
        for (let i=0; i<104; ++i) apps.push({id:"id"+i,name:"App "+i});
        const rows = Catalog.snapshot(apps,state,[]);
        compare(rows.find(r=>r.id==="kitty").driver, "Charles Leclerc");
        compare(rows.find(r=>r.id==="obsidian").driver, "Lewis Hamilton");
        compare(rows.find(r=>r.id==="firefox").driver, "George Russell");
        compare(new Set(rows.map(r=>r.driver)).size,22);
        const restored = Catalog.readState(JSON.stringify(state));
        restored.apps.id101.pinned = true;
        const subset = Catalog.snapshot(apps.reverse().slice(0,13),restored,[]);
        for (const app of subset) {
            verify(app.driver.includes(" "));
            compare(app.driver,rows.find(r=>r.id===app.id).driver);
        }
    }
    function test_visibleRowsAndPersistentNumbers() {
        const state = Catalog.readState(null);
        const entries = [{id:"x",name:"Same"}, {id:"x",name:"Copy"},
                         {id:"y",name:"Same"}, {id:"hide",noDisplay:true,name:"Hidden"}];
        for (let i=0; i<101; ++i) entries.push({id:"app"+i,name:"Item "+i});
        const list = Catalog.snapshot(entries,state,["x"]);
        compare(list.length,103);
        compare(list.find(a=>a.id==="x").running,true);
        verify(!list.some(a=>a.noDisplay || a.id==="hide"));
        compare(new Set(list.map(a=>a.number)).size,103);
        const number = list.find(a=>a.id==="y").number;
        state.apps.y.pinned = true;
        state.apps.y.uses = 9;
        state.apps.y.aliases = ["notes"];
        const reloaded = Catalog.readState(JSON.stringify(state));
        const row = Catalog.snapshot([entries[2]],reloaded,[])[0];
        compare(row.number,number);
        compare(row.uses,9);
        verify(row.pinned && row.aliases.includes("notes"));
    }
    function test_corruptState() {
        for (const raw of ["", "{", "{}", '{"version":42}', '{"version":1,"apps":{"x":null}}']) {
            let rejected = false;
            try { Catalog.readState(raw); } catch (_) { rejected = true; }
            verify(rejected);
        }
    }
    function test_staleActionDoesNotFallBackToEntry() {
        let calls = [];
        const entry = {id:"app",execute:()=>calls.push("app"),actions:[
            {id:"new",execute:()=>calls.push("new")}]};
        verify(!Catalog.execute(null,"app",""));
        verify(!Catalog.execute(entry,"app","missing"));
        verify(!Catalog.execute(entry,"different",""));
        verify(Catalog.execute(entry,"app","new"));
        verify(Catalog.execute(entry,"app",""));
        entry.noDisplay = true;
        verify(!Catalog.execute(entry,"app",""));
        compare(calls.join(","),"new,app");
    }
}
