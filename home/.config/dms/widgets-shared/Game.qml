pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The game being played, found through its window: Steam, Lutris and Prism Launcher leave their name in
// the environment of what they start.
Item {
    id: root

    // { name, appid, source, started } or null
    property var current: null
    readonly property bool playing: current !== null
    // Shows the gaming card without a game: dms ipc call scene preview game
    property bool pretend: false
    readonly property var windows: Niri.windows.filter(w => asked[key(w)])
    // The monitors it has windows on.
    readonly property var screens: {
        const spaces = new Set(windows.map(w => w.workspace_id));
        return Niri.workspaces.filter(w => spaces.has(w.id)).map(w => w.output);
    }

    property var asked: ({}) // key: game or null
    property var waiting: []
    // Every X11 window has the same pid, so that alone does not tell them apart.
    function key(w: var): string {
        return `${w.id}:${w.pid}:${w.app_id ?? ""}`;
    }

    function look(): void {
        const keys = Niri.windows.filter(w => w.pid > 0).map(key);
        const known = {};
        for (const k of keys)
            if (k in asked)
                known[k] = asked[k];
        asked = known;
        const games = keys.map(k => asked[k]).filter(Boolean);
        if (games.length > 0) {
            gone.stop();
            if (current?.appid !== games[0].appid || current?.name !== games[0].name)
                current = games[0];
        } else if (current) {
            // Launchers close one window before the next one opens.
            gone.start();
        }
        waiting = keys.filter(k => !(k in asked));
        if (waiting.length > 0 && !finder.running)
            finder.running = true;
    }

    Connections {
        target: Niri
        function onWindowsChanged() {
            Qt.callLater(root.look);
        }
    }

    Timer {
        id: gone
        interval: 8000
        onTriggered: root.current = null
    }

    Process {
        id: finder
        property var keys: []
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/widgets-shared/bin/game.py", ...root.waiting]
        onRunningChanged: if (running) keys = root.waiting
        stdout: StdioCollector {
            onStreamFinished: {
                let found = {};
                try {
                    found = JSON.parse(text);
                } catch (e) {}
                const next = Object.assign({}, root.asked);
                for (const k of finder.keys)
                    next[k] = found[k] ?? null;
                root.asked = next;
                Qt.callLater(root.look);
            }
        }
    }
}
