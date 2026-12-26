pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// niri's own list of windows and workspaces, read straight from niri so it does not depend on Dux.
Item {
    id: root

    property var windows: []
    property var workspaces: []
    readonly property bool present: Quickshell.env("NIRI_SOCKET") !== null && Quickshell.env("NIRI_SOCKET") !== ""

    // Whether it is the niri of extras/workspace-transitions, which keeps a window named dux-gap between two workspaces.
    property bool gapLayers: false

    function activeWorkspace(screenName: string): var {
        return workspaces.find(w => w.output === screenName && w.is_active) ?? null;
    }

    // Whether there is any window on the workspace that a screen shows.
    function occupied(screenName: string): bool {
        const workspace = activeWorkspace(screenName);
        return workspace !== null && windows.some(w => w.workspace_id === workspace.id);
    }

    // Whether windows leave next to nothing of a screen's desktop in sight.
    function covered(screenName: string, width: real, height: real): bool {
        const workspace = activeWorkspace(screenName);
        if (!workspace || width <= 0)
            return false;
        const columns = {};
        for (const w of windows) {
            if (w.workspace_id !== workspace.id || !w.layout)
                continue;
            const [tileWidth, tileHeight] = w.layout.tile_size;
            if (tileWidth >= width * 0.95 && tileHeight >= height * 0.85)
                return true;
            if (!w.is_floating) {
                const column = w.layout.pos_in_scrolling_layout?.[0] ?? 1;
                columns[column] = Math.max(columns[column] ?? 0, tileWidth);
            }
        }
        return Object.values(columns).reduce((sum, w) => sum + w, 0) >= width * 0.93;
    }

    function take(event: var): void {
        const [kind, d] = Object.entries(event)[0] ?? [];
        switch (kind) {
        case "WorkspacesChanged":
            workspaces = d.workspaces;
            break;
        case "WorkspaceActivated": {
            const output = workspaces.find(w => w.id === d.id)?.output;
            workspaces = workspaces.map(w => w.output === output ? Object.assign({}, w, { is_active: w.id === d.id }) : w);
            break;
        }
        case "WindowsChanged":
            windows = d.windows;
            break;
        case "WindowOpenedOrChanged":
            windows = windows.filter(w => w.id !== d.window.id).concat([d.window]);
            break;
        case "WindowClosed":
            windows = windows.filter(w => w.id !== d.id);
            break;
        case "WindowLayoutsChanged": {
            const layouts = new Map(d.changes);
            windows = windows.map(w => layouts.has(w.id) ? Object.assign({}, w, { layout: layouts.get(w.id) }) : w);
            break;
        }
        }
    }

    Process {
        running: root.present
        command: ["niri", "msg", "--json", "version"]
        stdout: StdioCollector {
            onStreamFinished: root.gapLayers = /"compositor":"[^"]*gap layers/.test(text)
        }
    }

    Process {
        id: stream
        running: root.present
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.take(JSON.parse(line));
                } catch (e) {}
            }
        }
        onExited: again.restart()
    }

    Timer {
        id: again
        interval: 5000
        onTriggered: stream.running = root.present
    }
}
