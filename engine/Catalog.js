.pragma library

// 2026 grid, https://www.formula1.com/en/drivers (17 Dec 2026).
// Stable application numbers are the keys; result positions are transient.
const grid = [
    [1,"Lando Norris"], [81,"Oscar Piastri"], [3,"Max Verstappen"], [6,"Isack Hadjar"],
    [16,"Charles Leclerc"], [44,"Lewis Hamilton"], [12,"Kimi Antonelli"], [63,"George Russell"],
    [14,"Fernando Alonso"], [18,"Lance Stroll"], [23,"Alexander Albon"], [55,"Carlos Sainz"],
    [10,"Pierre Gasly"], [43,"Franco Colapinto"], [30,"Liam Lawson"], [41,"Arvid Lindblad"],
    [87,"Oliver Bearman"], [51,"Rafael Câmara"], [27,"Nico Hülkenberg"], [5,"Gabriel Bortoleto"],
    [11,"Sergio Pérez"], [77,"Valtteri Bottas"]
];

// Use every driver once per 22 allocated numbers. Reserve real race numbers
// in their block first, then fill the gaps in team order. No state migration.
const assignments = new Map();
function driverFor(number) {
    const n = Number(number);
    if (!assignments.has(n)) {
        const start = n - (n-1) % grid.length;
        const others = [];
        for (const [seat,name] of grid) {
            if (seat >= start && seat < start + grid.length) assignments.set(seat,name);
            else others.push(name);
        }
        for (let i=0, j=0; i<grid.length; ++i)
            if (!assignments.has(start+i)) assignments.set(start+i,others[j++]);
    }
    return assignments.get(n);
}

function readState(text) {
    const state = text === null ? {version: 1, apps: {}} : JSON.parse(text);
    if (state?.version !== 1 || !state.apps || typeof state.apps !== "object" || Array.isArray(state.apps))
        throw new Error("Unknown usage format");
    const numbers = new Set();
    for (const id of Object.keys(state.apps)) {
        const app = state.apps[id];
        if (!id || !app || typeof app.number !== "string" || !/^(0[1-9]|[1-9]\d+)$/.test(app.number)
                || numbers.has(app.number) || !Number.isSafeInteger(app.uses) || app.uses < 0
                || typeof app.pinned !== "boolean" || !Array.isArray(app.aliases)
                || !app.aliases.every(a => typeof a === "string"))
            throw new Error("Invalid usage record");
        numbers.add(app.number);
    }
    state.apps = Object.assign(Object.create(null), state.apps);
    return state;
}

function snapshot(entries, state, classes) {
    const unique = new Map();
    for (const e of entries)
        if (e && e.id && e.name && !e.noDisplay && !unique.has(e.id))
            unique.set(e.id, e);

    const running = new Set(classes.filter(Boolean).map(s => s.toLowerCase()));
    const apps = state.apps;
    const used = new Set(Object.keys(apps).map(id => apps[id].number));
    // Keep the original six numbers when available, without seeding fake usage.
    const preferred = {zen:"01", kitty:"16", obsidian:"44", spotify:"04", thunar:"14", firefox:"63"};
    function assign(id, number) {
        apps[id] = {number, pinned:false, uses:0, aliases:[]};
        used.add(number);
    }
    for (const id of Object.keys(preferred))
        if (unique.has(id) && !apps[id] && !used.has(preferred[id]))
            assign(id, preferred[id]);

    let next = 1;
    return Array.from(unique.keys()).sort().map(id => {
        if (!apps[id]) {
            while (used.has(String(next).padStart(2, "0"))) ++next;
            assign(id, String(next++).padStart(2, "0"));
        }
        const e = unique.get(id);
        const actions = Array.from(e.actions || []).filter(a => a && a.id && a.name)
            .map(a => ({id:a.id, name:a.name}));
        return Object.assign({}, apps[id], {
            id, name:e.name, driver:driverFor(apps[id].number),
            genericName:e.genericName || "", comment:e.comment || "",
            icon:e.icon || "", keywords:Array.from(e.keywords || []), actions,
            running: running.has(id.toLowerCase()) || running.has((e.startupClass || "").toLowerCase())
        });
    });
}

function execute(entry, id, actionId) {
    if (!entry || !id || entry.id !== id || entry.noDisplay) return false;
    const target = actionId ? Array.from(entry.actions || []).find(a => a && a.id === actionId) : entry;
    if (!target || typeof target.execute !== "function" || target.execString === "") return false;
    target.execute();
    return true;
}
