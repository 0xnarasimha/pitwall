.pragma library

// The monitor to query: live one when it reports a workspace, else the
// last held workspace (Hyprland reads null during some focus transitions).
function effectiveMonitor(monitor, held) {
    if (!monitor)
        return null;
    if (monitor.activeWorkspace || !held)
        return monitor;
    return {x: monitor.x, y: monitor.y, width: monitor.width, height: monitor.height,
            activeWorkspace: held};
}

// Pure mapping from Hyprland toplevel IPC data to preview tiles. Coordinates
// come back in monitor space (origin at the monitor's top-left); the preview
// scales them to fit its drafting frame. Real PITWALL windows are layer
// surfaces, never toplevels, so the launcher can never capture itself here.
function tiles(toplevels, monitor) {
    if (!toplevels || !monitor || !monitor.activeWorkspace)
        return [];
    const workspaceId = monitor.activeWorkspace.id;
    if (workspaceId === undefined || workspaceId === null)
        return [];
    const originX = Number(monitor.x) || 0;
    const originY = Number(monitor.y) || 0;
    const result = [];
    for (const toplevel of toplevels) {
        const ipc = toplevel && toplevel.lastIpcObject;
        if (!ipc || ipc.hidden)
            continue;
        const onWorkspace = toplevel.workspace ? toplevel.workspace.id : ipc.workspace && ipc.workspace.id;
        if (onWorkspace === undefined || onWorkspace === null || onWorkspace !== workspaceId)
            continue;
        const at = ipc.at, size = ipc.size;
        if (!at || !size || !(Number(size[0]) > 0) || !(Number(size[1]) > 0))
            continue;
        const focus = Number(ipc.focusHistoryID);
        const recent = isFinite(focus) ? Math.max(0, 50 - focus) : 0;
        result.push({
            x: Number(at[0]) - originX,
            y: Number(at[1]) - originY,
            width: Number(size[0]),
            height: Number(size[1]),
            z: (ipc.floating ? 1000 : 0) + recent,
            toplevel: toplevel,
            ipc: ipc
        });
    }
    return result;
}
