import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import "../../widgets-shared"
import "skies.js" as Skies

// Draws the wallpaper's layers over the wallpaper itself.
//   dms ipc call scene set weather off      (or: light, depth, behind, motion, rain, snow, fog, lightning, dust, clouds; on/off)
//   dms ipc call scene screens all          (or: largest, or names with commas between)
//   dms ipc call scene preview snow         (or any other kind in skies.js, all, beat, game, off)
Item {
    id: root

    // Set by Dux.
    property string pluginId: "wallpaperScene"
    property var pluginService: null

    readonly property var effects: ["light", "depth", "behind", "motion", "weather", ...Object.keys(Skies.effects)]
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

    Binding { target: Scene; property: "wanted"; value: root.setting("screen", "largest") }
    Binding { target: Scene; property: "usual"; value: root.effects.reduce((all, e) => Object.assign(all, { [e]: root.setting(e, true) }), {}) }
    Binding { target: Scene; property: "chosen"; value: root.setting("chosen", {}) }
    Binding { target: Game; property: "pretend"; value: Scene.preview === "game" }
    Component.onDestruction: Scene.wanted = ""

    IpcHandler {
        target: "scene"

        function set(part: string, state: string): string {
            if (!root.effects.includes(part) || !["on", "off"].includes(state))
                return `scene set ${root.effects.join("|")} on|off`;
            root.pluginService?.savePluginData?.(root.pluginId, part, state === "on");
            root.revision++;
            return part + " " + state;
        }
        function screens(which: string): string {
            root.pluginService?.savePluginData?.(root.pluginId, "screen", which);
            root.revision++;
            return "The scene is on: " + (Quickshell.screens.map(s => s.name).filter(Scene.shows).join(", ") || "no screen");
        }
        function preview(what: string): string {
            const all = Object.keys(Skies.looks).concat("all", "beat", "game", "off");
            if (!all.includes(what))
                return "scene preview " + all.join("|");
            tour.at = 0;
            Scene.preview = what;
            return what;
        }
        function status(): string {
            return JSON.stringify({ listening: Scene.listening, level: Scene.level, weather: weather.item?.kind ?? "", showing: stage.kind, wind: weather.item?.wind ?? 0, game: Game.current?.name ?? "",
                screens: Scene.scenes.filter(s => s.active).map(s => ({ name: s.name, layers: s.inLayers, lit: s.lit, still: s.still, moves: s.subjects.map(p => p.moves), lean: [s.lean.x, s.lean.y] })) });
        }
    }

    // Preview "all": one kind after the other.
    Timer {
        id: tour
        property int at: 0
        readonly property string kind: running ? Object.keys(Skies.looks)[at] : ""
        interval: 6000
        repeat: true
        running: Scene.preview === "all"
        onTriggered: at + 1 < Object.keys(Skies.looks).length ? at++ : Scene.preview = "off"
    }

    // The weather to show.
    QtObject {
        id: stage
        readonly property string outside: weather.item?.kind ?? ""
        readonly property string kind: tour.kind || (Skies.looks[Scene.preview] ? Scene.preview : outside)
    }

    // In its own file, so that whatever happens to Dux's weather only costs the weather.
    Loader {
        id: weather
        active: Scene.scenes.some(s => s.active && s.on("weather"))
        source: "WeatherNow.qml"
    }

    Variants {
        model: Quickshell.screens.filter(s => Scene.shows(s.name))

        PanelWindow {
            id: window
            required property var modelData
            readonly property var scene: Scene.of(modelData.name)
            screen: modelData
            visible: scene !== null && (scene.inLayers || scene.on("weather") && stage.kind !== "") && !stack.renewing
            color: "transparent"
            WlrLayershell.namespace: "dux-scene"
            WlrLayershell.layer: WlrLayer.Background
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }

            mask: Region {} // the mouse has a window of its own, below

            // Without layers for this wallpaper there is still the weather.
            Item {
                anchors.fill: parent
                readonly property bool complete: !(window.scene?.inLayers ?? false) || (wall.status === Image.Ready && front.ready)
                opacity: complete ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }

                Layer { id: wall; visible: !own.ready; source: window.scene?.inLayers ? window.scene.file("wall.jpg") : "" }
                Own { id: own; scene: window.scene; part: "back" }
                // One that draws itself also draws the light on it.
                Layer { visible: !own.ready; source: window.scene?.lit ? window.scene.file("light.jpg") : ""; opacity: window.scene?.glow ?? 0 }

                Beam { anchors.fill: parent; scene: window.scene }
                Sky {}

                Subjects { id: front; part: "front"; scene: window.scene?.inLayers ? window.scene : null }
                Subjects { visible: !own.ready; light: true; scene: window.scene?.lit ? window.scene : null; opacity: window.scene?.glow ?? 0 }

                Loader {
                    active: (window.scene?.dusty ?? false) && !window.scene.info.own
                    sourceComponent: Specks { scene: window.scene }
                }
                Sky { front: true }
            }

            // Changes from one kind of weather to the next by fading.
            component Sky: Loader {
                id: air
                property bool front: false
                property string kind: ""
                readonly property string wanted: !window.scene?.on("weather") ? "" : window.scene.info?.sky && (stage.kind === "" || Skies.calm.includes(stage.kind)) ? window.scene.info.sky : stage.kind
                onWantedChanged: change.restart()
                Component.onCompleted: kind = wanted
                anchors.fill: parent
                active: kind !== "" && window.scene !== null
                source: "Weather.qml"
                onLoaded: {
                    item.front = front;
                    item.scene = Qt.binding(() => window.scene);
                    item.kind = Qt.binding(() => air.kind);
                    item.wind = Qt.binding(() => weather.item?.wind ?? 0);
                    item.day = Qt.binding(() => weather.item?.day ?? true);
                }
                SequentialAnimation {
                    id: change
                    NumberAnimation { target: air; property: "opacity"; to: 0; duration: 700; easing.type: Easing.InOutQuad }
                    // Empty in between, or the old flakes would fall on in the new weather.
                    ScriptAction { script: { air.kind = ""; air.kind = air.wanted; } }
                    NumberAnimation { target: air; property: "opacity"; to: 1; duration: 1100; easing.type: Easing.InOutQuad }
                }
            }

            component Layer: Image {
                readonly property rect frame: window.scene?.frame ?? Qt.rect(0, 0, 0, 0)
                x: frame.x
                y: frame.y
                width: frame.width
                height: frame.height
                asynchronous: true
                smooth: true
                mipmap: true
            }
        }
    }

    // The mouse is only of interest for depth. Not in the window above, because niri keeps the mouse from what is pinned
    // behind the workspaces, as the add-on workspaceSlide does with that one. Dux's desktop menu lies underneath, so right
    // clicks are passed on to it; should a Dux update take that away, the mouse is left alone.
    Variants {
        model: Quickshell.screens.filter(s => Scene.shows(s.name))

        PanelWindow {
            id: feeler
            required property var modelData
            readonly property var scene: Scene.of(modelData.name)
            screen: modelData
            visible: (scene?.leaning ?? false) && typeof PopoutService?.desktopMenu === "function" && !stack.renewing
            color: "transparent"
            inputOnly: true
            WlrLayershell.namespace: "dux-scene-mouse"
            WlrLayershell.layer: WlrLayer.Background
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.RightButton
                onPositionChanged: mouse => {
                    if (feeler.scene)
                        feeler.scene.pointer = Qt.point(2 * mouse.x / width - 1, 2 * mouse.y / height - 1);
                }
                onClicked: mouse => PopoutService.desktopMenu()?.open(feeler.screen, mouse.x, mouse.y, false)
            }
        }
    }

    // niri stacks what is pinned there by age. A wallpaper that Dux makes anew, as after plugging in a screen, would cover
    // the scene, and Dux's desktop menu the mouse. Then ours are made anew as well.
    Timer {
        id: stack
        property bool renewing: false
        property int left: 0
        function look(): void {
            if (!CompositorService.isNiri)
                return;
            left = 3; // the wallpaper comes once its picture has loaded
            restart();
        }
        function covered(layers: var): bool {
            return Quickshell.screens.some(s => {
                const names = layers.filter(l => l.output === s.name).map(l => l.namespace);
                const over = (theirs, ours) => names.includes(ours) && names.lastIndexOf(theirs) > names.indexOf(ours);
                return over("quickshell", "dux-scene") || over("dms:desktop-input", "dux-scene-mouse");
            });
        }
        interval: 2000
        repeat: true
        onTriggered: {
            if (--left <= 0)
                stop();
            Proc.runCommand("wallpaperScene.stack", ["niri", "msg", "-j", "layers"], (output, code) => {
                if (code !== 0 || !covered(JSON.parse(output)))
                    return;
                renewing = true;
                Qt.callLater(() => renewing = false);
            }, 0);
        }
        Component.onCompleted: look()
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            stack.look();
        }
    }
    Connections {
        target: IdleService
        function onIsShellLockedChanged() {
            if (!IdleService.isShellLocked)
                stack.look();
        }
    }
}
