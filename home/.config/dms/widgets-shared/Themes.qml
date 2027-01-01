pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// What themes bring besides their wallpaper: how the clock and cards look, widgets, logic, settings, and how workspaces change. dux-theme tells which
// there is and whether it may run, as the theme picker asks before that. The names are those of the folders of the themes.
Singleton {
    id: root

    readonly property string config: Quickshell.env("HOME") + "/.config/dms/"
    readonly property string folder: Quickshell.env("HOME") + "/.local/share/dux-themes/"
    // { theme: { run: "yes", "no" or "ask", shipped: with the dotfiles, look: [names of files], widgets: [the same], logic: [{ name, for, off }],
    //   transition: { title, about, motion } } }. The one without a name is what you have for all themes.
    property var all: ({})
    property string current: "" // the theme that is on
    function at(theme: string): string { // its folder
        return theme ? folder + theme + "/" : config;
    }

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

    // === Logic: Rule.qml ===
    signal tried(string path) // to see what it does
    function rules(widget: string): var {
        return [].concat(...[...new Set(["", current])].map(theme => all[theme]?.run !== "yes" ? [] : all[theme].logic.filter(l => !l.off && (!l.for.length || l.for.includes(widget))).map(l => `${at(theme)}logic/${l.name}.qml`)));
    }

    // === Settings of a theme: options.json in its folder ===
    // [{ id, text, kind: "number", "yes", "text", "colour" or "choice", value, min, max, unit, choices }]. Code asks option("id", what it is without one).
    readonly property var basics: [
        { id: "speed", text: "Speed of movement", kind: "number", value: 100, min: 25, max: 300, unit: "%" },
        { id: "ease", text: "Way of moving", kind: "choice", value: "Soft landing", choices: ["Soft landing", "Soft both ways", "Even", "Past it and back", "Bouncing"] },
        { id: "barStep", text: "Redaction: wait for each line", kind: "number", value: 12, min: 0, max: 60, unit: " ms" },
        { id: "barTilt", text: "Redaction: how crooked", kind: "number", value: 100, min: 0, max: 400, unit: "%" }
    ]
    property var own: [] // what the file has
    readonly property var options: [...basics.map(b => Object.assign({}, b, own.find(o => o.id === b.id) ?? {}, { basic: true })), ...own.filter(o => !basics.some(b => b.id === o.id))]
    readonly property var values: own.reduce((found, o) => Object.assign(found, { [o.id]: o.value }), {})
    function option(id: string, without: var): var {
        return values[id] ?? without;
    }
    // Without a value it is gone, or for the basic ones as it was
    function choose(id: string, value: var): void {
        keep(value === undefined ? own.filter(o => o.id !== id) : own.some(o => o.id === id) ? own.map(o => o.id === id ? Object.assign({}, o, { value: value }) : o) : [...own, { id: id, value: value }]);
    }
    function keep(all: var): void {
        own = all;
        settings.setText(JSON.stringify(all, null, 1) + "\n");
    }
    FileView {
        id: settings
        path: root.at(root.current) + "options.json"
        printErrors: false
        atomicWrites: true
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const found = JSON.parse(text());
                root.own = Array.isArray(found) ? found.filter(o => typeof o?.id === "string") : [];
            } catch (e) {
                console.warn(path, e);
            }
        }
        onLoadFailed: root.own = []
    }

    // Something in the folder of a theme was changed from here, by who may run it.
    function changed(path: string): void {
        if (!path.startsWith(folder))
            return refresh();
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
        blockLoading: true
        watchChanges: true
        onFileChanged: {
            reload();
            root.refresh();
        }
        onLoaded: {
            try {
                root.current = JSON.parse(text()).name ?? "";
            } catch (e) {}
        }
    }
}
