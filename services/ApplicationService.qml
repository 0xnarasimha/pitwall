import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../engine/Catalog.js" as Catalog

Scope {
    id: apps
    required property bool active
    property var rows: []
    readonly property string notice: usage.notice
    readonly property var classes: {
        const names = [];
        if (active) {
            for (const t of Hyprland.toplevels.values)
                names.push(t.wayland?.appId, t.lastIpcObject?.class, t.lastIpcObject?.initialClass);
        }
        return names;
    }
    onClassesChanged: {
        if (active) Qt.callLater(apps.refresh);
    }

    UsageService {
        id: usage
        onInitializedChanged: apps.refresh()
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { Qt.callLater(apps.refresh); }
    }

    function refresh() {
        if (!usage.initialized) return;
        const count = Object.keys(usage.state.apps).length;
        const entries = Catalog.snapshot(DesktopEntries.applications.values, usage.state, classes);
        for (const entry of entries) {
            const icon = entry.icon || entry.id;
            entry.iconUrl = icon.startsWith("/") ? "file://" + icon :
                Quickshell.iconPath(icon,true) || Quickshell.iconPath(entry.name.split(" ")[0].toLowerCase(),true) || "";
        }
        rows = entries;
        if (count !== Object.keys(usage.state.apps).length) usage.save();
    }

    function pin(id: string) {
        const record = usage.state.apps[id];
        if (!record) return;
        record.pinned = !record.pinned;
        usage.save();
        refresh();
    }

    function launch(id: string, action: string): bool {
        const record = usage.state.apps[id];
        if (!record || !Catalog.execute(DesktopEntries.byId(id), id, action)) return false;
        record.uses++;
        usage.save();
        return true;
    }
}
