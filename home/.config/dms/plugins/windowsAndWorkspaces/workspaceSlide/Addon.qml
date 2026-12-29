import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "../../../widgets-shared"
import "transition"
import "transition/styles.js" as Styles

// Workspaces change as the theme wants it: niri moves them (motion), and something is drawn over the gap between them
// while they pass (drawing). transition/styles.js has them all. Drawing needs the niri of extras/workspace-transitions: only niri
// itself knows where the gap is at the moment it is shown, and anything that is a little beside it looks wrong.
//   dms ipc call transition use frost        for the theme that is on; auto is its own again
//   dms ipc call transition everywhere wave  for every theme; auto is each its own again
//   dms ipc call transition play             shows it
//   dms ipc call transition status
Item {
    id: root

    // Set by Dux.
    property string pluginId: "workspaceSlide"
    property var pluginService: null

    property int revision: 0
    function setting(key: string, fallback: var): var {
        revision;
        return pluginService?.loadPluginData?.(pluginId, key, fallback) ?? fallback;
    }
    Connections {
        target: root.pluginService
        ignoreUnknownSignals: true
        function onPluginDataChanged(changed) {
            if (changed === root.pluginId)
                root.revision++;
        }
    }

    Choice {
        id: choice
        chosen: root.setting("chosen", {})
    }
    readonly property string style: choice.style

    // === Motion ===
    readonly property bool moving: setting("motion", true)
    readonly property real pace: Math.max(0.25, setting("speed", 100) / 100)
    readonly property var motion: moving ? Styles.faster(choice.look.motion, pace) : Styles.read(calm.content || theirs.content)
    readonly property real slowdown: Number(/slowdown ([\d.]+)/.exec(theirs.content)?.[1] ?? 1) || 1
    readonly property string wanted: "// Written by Dux's plugin \"Workspace transitions\".\n"
        + (moving ? `animations {\n    workspace-switch {\n        ${Styles.kdl(motion)}\n    }\n}\n` : "")
    onWantedChanged: later.restart()

    // What Dux itself has set for niri
    FileView {
        id: theirs
        property string content: ""
        path: Quickshell.env("HOME") + "/.config/niri/dms/animations.kdl"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: content = text()
    }
    // The plugin "Calm workspaces" comes after that, if it is on.
    FileView {
        id: addons
        property string content: ""
        path: Quickshell.env("HOME") + "/.config/niri/dms/addons.kdl"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: content = text()
    }
    FileView {
        id: calm
        property string content: ""
        path: /"([^"]+\/calmWorkspaces\/niri\.kdl)"/.exec(addons.content)?.[1] ?? ""
        printErrors: false
        onPathChanged: content = ""
        onLoaded: content = text()
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/niri/workspace-motion.kdl"
        printErrors: false
        blockLoading: true
    }
    // The name of a theme and what it wants do not arrive together.
    Timer {
        id: later
        interval: 200
        onTriggered: {
            if (!choice.ready)
                restart();
            else if (Niri.present && file.text() !== root.wanted) {
                NiriService.suppressNextToast?.(); // or Dux says that niri has read its settings again
                file.setText(root.wanted);
            }
        }
    }
    Component.onCompleted: {
        later.restart();
        // This was a setting of its own once.
        if (!setting("drawing", true)) {
            pluginService.savePluginData("wallpaperScene", "workspaces", false);
            pluginService.savePluginData(pluginId, "drawing", undefined);
        }
    }
    // Switched off, not merely closed with Dux: then niri moves them as Dux has set.
    Component.onDestruction: {
        if (!["windowsAndWorkspaces", pluginId].every(id => SettingsData.getPluginSetting(id, "enabled", false)))
            Quickshell.execDetached(["rm", "-f", file.path]);
    }

    // === Drawing ===
    readonly property bool drawing: Niri.gapLayers && !Theme.reduceMotion && !/^\s*off\s*$/m.test(theirs.content)
    readonly property real strength: setting("strength", 100) / 100

    Variants {
        id: stages
        model: Niri.gapLayers ? Quickshell.screens : []
        Stage {
            style: root.style
            shader: choice.shader
            motion: root.motion
            slowdown: root.slowdown
            strength: root.strength
            allowed: root.drawing && !CompositorService.inOverview
        }
    }

    // niri says nothing of a swipe until the fingers are up. It moves the screen with the mouse on it.
    Swipe {
        id: swipe
        readonly property var stage: stages.instances.find(s => s.modelData.name === NiriService.currentOutput) ?? stages.instances[0] ?? null
        property var held: null
        wanted: Niri.present && root.drawing && root.setting("fingers", true)
        onTouched: stage?.touch()
        onBegan: {
            held = stage;
            held?.grab();
        }
        onMoved: (position, time) => held?.drag(position, time)
        onEnded: (position, speed, coasts) => held?.release(position, speed, coasts)
        onDropped: (held ?? stage)?.drop()
    }

    // niri draws a stage where its workspaces change, so to show it while they do not takes one of its own.
    property bool showing: false
    Variants {
        id: previews
        model: root.showing ? Quickshell.screens : []
        Stage {
            preview: true
            style: root.style
            shader: choice.shader
            motion: root.motion
            slowdown: root.slowdown
            strength: root.strength
            onShownChanged: {
                if (!shown)
                    Qt.callLater(() => root.showing = false);
            }
        }
    }
    function play(): void {
        showing = false;
        Qt.callLater(() => showing = Niri.gapLayers);
    }
    // The eye in the theme picker's Customize, and in the settings
    Connections {
        target: Scene
        function onPreviewChanged() {
            if (Scene.preview !== "transition")
                return;
            root.play();
            Qt.callLater(() => Scene.preview = "off");
        }
    }

    function choose(theme: string, name: string): void {
        pluginService?.savePluginData?.(pluginId, "chosen", choice.having(theme, name));
        revision++;
    }
    readonly property string answer: Niri.gapLayers ? style : style + ", but nothing is drawn: this niri lacks the patch. Choose Workspace transitions in install.sh, then log out and in"
    function known(name: string): bool {
        return name === "auto" || name in choice.styles;
    }
    readonly property string names: Object.entries(choice.styles).map(([name, s]) => `${name === style ? "*" : " "} ${name.padEnd(10)} ${s.about}`).join("\n")

    IpcHandler {
        target: "transition"

        function use(name: string): string {
            if (!root.known(name))
                return "transition use NAME, or auto for the theme's own:\n" + root.names;
            root.choose(choice.theme, name);
            root.play();
            return root.answer;
        }
        function everywhere(name: string): string {
            if (!root.known(name))
                return "transition everywhere NAME, or auto for each theme its own:\n" + root.names;
            root.pluginService?.savePluginData?.(root.pluginId, "chosen", name === "auto" ? {} : { "*": name });
            root.revision++;
            root.play();
            return root.answer;
        }
        function play(): string {
            root.play();
            return root.answer;
        }
        function list(): string {
            return root.names;
        }
        // From dux-theme: when a theme is saved and when it is removed
        function keep(theme: string): string {
            root.choose(theme, root.style);
            return root.style;
        }
        function forget(theme: string): string {
            root.choose(theme, "auto");
            return "auto";
        }
        function status(): string {
            return JSON.stringify({ theme: choice.theme, own: choice.own, style: root.style, drawing: root.drawing, motion: root.motion, slowdown: root.slowdown,
                strength: root.strength, fingers: swipe.state_, patched: Niri.gapLayers, screens: stages.instances.map(s => ({ name: s.modelData.name, shown: s.shown, first: s.first, frames: s.frames, length: s.total, swipe: s.verdict })) });
        }
    }
}
