pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// What themes bring besides their wallpaper: how the clock and cards look, widgets, and how workspaces change. dux-theme tells which
// there is and whether it may run, as the theme picker asks before that. The names are those of the folders of the themes.
Singleton {
    id: root

    readonly property string config: Quickshell.env("HOME") + "/.config/dms/"
    readonly property string folder: Quickshell.env("HOME") + "/.local/share/dux-themes/"
    property var all: ({}) // { theme: { run: "yes", "no" or "ask", shipped: with the dotfiles, look: [names of files], widgets: [the same], transition: { title, about, motion } } }

    function has(theme: string, kind: string, file: string): bool {
        return all[theme]?.run === "yes" && all[theme][kind].includes(file);
    }
    function having(kind: string, file: string): var {
        return Object.keys(all).filter(theme => has(theme, kind, file));
    }
    // Where the code is, of a theme or your own
    function look(name: string, card: string): string {
        return has(name, "look", card) ? `${folder}${name}/look/${card}.qml` : `${config}looks/${name}/${card}.qml`;
    }
    function clock(name: string): string {
        return has(name, "look", "clock") ? `${folder}${name}/look/clock.qml` : `${config}clocks/${name}.qml`;
    }
    function widget(look: string, name: string): string {
        return has(look, "widgets", name) ? `${folder}${look}/widgets/${name}.qml` : `${config}widgets/${name}.qml`;
    }
    readonly property var transitions: Object.keys(all).filter(theme => all[theme].transition && all[theme].run === "yes")
        .reduce((found, theme) => Object.assign(found, { [theme]: Object.assign({ shader: `${folder}${theme}/transition.frag.qsb` }, all[theme].transition) }), {})

    // Something in the folder of a theme was changed from here, by who may run it.
    function changed(path: string): void {
        if (!path.startsWith(folder))
            return;
        allow.command = [ask.command[0], "--allow", path.slice(0, path.indexOf("/", folder.length))];
        allow.running = true;
    }
    Process {
        id: allow
        onExited: root.refresh()
    }
    function refresh(): void {
        ask.running = false;
        ask.running = true;
    }
    Process {
        id: ask
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/dux-theme", "--brings"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (JSON.stringify(root.all) !== JSON.stringify(JSON.parse(text)))
                        root.all = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Connections {
        target: Scene
        function onMade(): void {
            root.refresh();
        }
    }
    // Written at each change of theme
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/dux-theme.json"
        printErrors: false
        watchChanges: true
        onFileChanged: root.refresh()
    }
}
