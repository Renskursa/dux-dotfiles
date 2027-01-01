import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "../../../widgets-shared"

// Sets in Dux what dux-theme works out, without a restart.
//   dms ipc call themes toggle          (Super+F10)
//   dms ipc call themes use fox
//   dms ipc call themes customize      a panel for the one in use
//   dms ipc call themes workshop       its files and logic
Item {
    id: root

    // Set by Dux.
    property string pluginId: "themeSwitcher"
    property var pluginService: null

    property var themes: []
    readonly property string current: themes.find(t => t.current)?.name ?? ""
    property bool picking: false
    readonly property bool busy: tool.running || settle.running

    IpcHandler {
        target: "themes"

        function toggle(): string {
            if (root.picking) {
                root.picking = false;
                return "closed";
            }
            return root.show() ? "open" : "busy";
        }
        function use(name: string): string {
            return root.use(name) ? name : "busy";
        }
        function workshop(): string {
            return root.run(["--list"], text => {
                root.themes = JSON.parse(text);
                root.crafting = true;
                root.customize(root.current);
            }) ? "open" : "busy";
        }
        function customize(): string {
            return root.run(["--list"], text => {
                root.themes = JSON.parse(text);
                root.customize(root.current);
            }) ? "open" : "busy";
        }
    }

    // Places are in pixels, so a screen of another size, such as after a change of resolution or scale, has them made anew.
    // They go by the names of the screens too, and those can change places at a restart: the model tells which is which.
    readonly property string sizes: JSON.stringify([...Quickshell.screens].filter(s => s.width > 0).reduce((all, s) => Object.assign(all, { [s.name]: [s.width, s.height, s.model] }), {}))
    onSizesChanged: resized.restart()
    Timer {
        id: resized
        interval: 2500 // screens come and go for a moment when they wake up
        running: true
        onTriggered: {
            if (root.sizes === "{}")
                return;
            if (root.busy || root.picking || root.tuning || written.running || !root.run(["--fit"], text => {
                const state = text.trim() ? JSON.parse(text) : null;
                if (state)
                    root.apply(state.name, state);
            }))
                restart();
        }
    }

    function show(): bool {
        return run(["--list"], text => {
            themes = JSON.parse(text);
            picking = themes.length > 0;
        });
    }
    function use(name: string): bool {
        return run(["--use", name], text => apply(name, JSON.parse(text)));
    }
    // The picker makes way for the picture that is taken of the desktop.
    function save(title: string): void {
        picking = false;
        run(["--save", title], show);
    }
    function remove(name: string): void {
        choose(themes.find(t => t.name === name)?.wallpaper ?? "", "", false);
        run(["--remove", name], () => name === current && themes.find(t => t.name === name)?.shipped ? use(name) : show());
    }

    // === Customizing the theme in use ===
    property bool tuning: false
    property var drafts: ({})   // of the workshop: { theme: { file: what is typed } }
    property bool opening: false
    property bool crafting: false // begins in the workshop
    property var stage: null    // the screen that it is about
    property var back: null     // the workspaces that were in sight
    function customize(name: string): void {
        if (name !== current) {
            opening = true;
            if (!use(name))
                opening = false;
            return;
        }
        opening = false;
        stage = Quickshell.screens.find(s => s.name === Scene.largest);
        picking = false;
        aside();
        tuning = true;
    }
    // An empty workspace, so that windows are not in the way; and back again.
    function aside(): void {
        const here = Niri.activeWorkspace(stage.name);
        if (back || !here || !Niri.windows.some(w => w.workspace_id === here.id))
            return;
        const empty = Math.max(...Niri.workspaces.filter(w => w.output === stage.name).map(w => w.idx));
        back = [[stage.name, here.idx], ...Niri.workspaces.filter(w => w.is_focused && w.output !== stage.name).map(w => [w.output, w.idx])];
        visit([[stage.name, empty]]);
    }
    function visit(places: var): void {
        Quickshell.execDetached(["sh", "-c", 'while [ $# -gt 1 ]; do niri msg action focus-monitor "$1"; niri msg action focus-workspace "$2"; shift 2; done', "sh", ...places.reduce((all, p) => all.concat(p), []).map(String)]);
    }
    onTuningChanged: {
        if (tuning)
            return panel.active = true;
        if (back)
            visit(back);
        back = null;
    }
    // Switches an effect for one wallpaper; without an effect all are as usual again. Without a wallpaper it is for all of them.
    function choose(wallpaper: string, effect: string, on: bool): void {
        const chosen = JSON.parse(JSON.stringify(Scene.chosen));
        if (effect && wallpaper)
            chosen[wallpaper] = Object.assign({}, chosen[wallpaper], { [effect]: on });
        else if (wallpaper)
            delete chosen[wallpaper];
        else if (effect) {
            for (const own of Object.values(chosen))
                delete own[effect];
            pluginService?.savePluginData?.("wallpaperScene", effect, on);
        }
        pluginService?.savePluginData?.("wallpaperScene", "chosen", chosen);
    }

    // The z-index of an object in a wallpaper; undefined is the usual one again
    function lift(wallpaper: string, object: string, z: var): void {
        const chosen = JSON.parse(JSON.stringify(Scene.chosen));
        chosen[wallpaper] = Object.assign({}, chosen[wallpaper], { z: Object.assign({}, chosen[wallpaper]?.z, { [object]: z }) });
        pluginService?.savePluginData?.("wallpaperScene", "chosen", JSON.parse(JSON.stringify(chosen)));
    }

    // Which code of your own is drawn over a wallpaper, or over all that have none of their own chosen
    function draw(wallpaper: string, name: string): void {
        const all = Object.assign({}, Scene.usual.code);
        if (wallpaper)
            all[wallpaper] = name;
        pluginService?.savePluginData?.("wallpaperScene", "code", wallpaper ? all : { "*": name });
    }

    function apply(name: string, state: var): void {
        // niri holds the old picture while everything changes, then fades to the new one.
        if (Niri.present)
            Quickshell.execDetached(["niri", "msg", "action", "do-screen-transition", "--delay-ms", "900"]);
        settle.name = name;
        settle.state = state;
        settle.restart();
    }
    Timer {
        id: settle
        property string name: ""
        property var state: null
        interval: 120
        onTriggered: {
            root.picking = false;
            for (const [store, values] of [[SettingsData, state.settings], [SessionData, state.session]]) {
                for (const key in values)
                    if (!(key in store) || key === "isLightMode")
                        continue;
                    else if (store === SettingsData && typeof values[key] !== "object" && !key.startsWith("currentTheme"))
                        store.set(key, values[key]); // which also tells niri, for corners
                    else
                        store[key] = values[key];
                store.saveSettings();
            }
            // Cards that were switched off stay off, whatever the theme has.
            for (const w of [...state.settings.desktopWidgetInstances, ...state.settings.lockScreenWidgetInstances ?? []])
                if (w.enabled && w.widgetType.endsWith("Card") && !root.pluginService?.loadedPlugins?.[w.widgetType] && SettingsData.getPluginSetting(w.widgetType, "enabled", true))
                    root.pluginService?.enablePlugin?.(w.widgetType);
            Theme.currentThemeCategory = state.settings.currentThemeCategory;
            Theme.switchTheme(state.settings.currentThemeName, true, false);
            Theme.setLightMode(state.session.isLightMode); // and new colours from the wallpaper
            written.restart();
        }
    }
    // Once Dux has written its files: what later differs from this was changed by hand.
    Timer {
        id: written
        interval: 1500
        onTriggered: root.run(["--used", settle.name], () => {
            if (root.opening || root.tuning)
                root.run(["--list"], text => {
                    root.themes = JSON.parse(text);
                    root.customize(root.current);
                });
        })
    }

    function run(options: var, then: var): bool {
        if (tool.running)
            return false;
        tool.then = then;
        // Dux leaves out of its files what is as it comes, such as the bars of a new installation.
        tool.environment = { DUX_LIVE: JSON.stringify({ barConfigs: SettingsData.barConfigs, dockConfigs: SettingsData.dockConfigs }), DUX_SCREENS: sizes };
        tool.command = [Quickshell.env("HOME") + "/.local/bin/dux-theme", ...options];
        return tool.running = true;
    }
    Process {
        id: tool
        property var then: null
        stdout: StdioCollector { id: answer }
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            if (code === 0)
                Qt.callLater(then, answer.text);
            else
                ToastService?.showError?.("Themes", complaint.text.trim().split("\n").pop());
        }
    }

    // === Code that a theme brings ===
    readonly property string doubtful: Scene.scenes.find(s => s.trust === "ask")?.folder ?? ""
    function allow(folder: string, yes: bool): void {
        run([yes ? "--allow" : "--refuse", folder], () => Scene.made()); // which has it looked at again
    }
    LazyLoader {
        active: root.doubtful !== "" && !root.picking && !root.busy
        Question {
            daemon: root
            folder: root.doubtful
        }
    }

    LazyLoader {
        id: panel
        Customize {
            daemon: root
            onGone: panel.active = false
        }
    }

    // Stays until it has faded out.
    onPickingChanged: if (picking) picker.active = true
    LazyLoader {
        id: picker
        Picker {
            daemon: root
            onGone: picker.active = false
        }
    }
}
