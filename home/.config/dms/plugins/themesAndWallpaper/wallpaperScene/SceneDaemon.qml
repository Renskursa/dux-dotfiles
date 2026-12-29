import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import "../../../widgets-shared"
import "skies.js" as Skies
import "windows"

// Draws the wallpaper's layers over the wallpaper itself.
//   dms ipc call scene set weather off      (or: light, depth, motion, rain, snow, fog, lightning, dust, clouds; on/off)
//   dms ipc call scene screens all          (or: largest, or names with commas between)
//   dms ipc call scene fps 24               (or: window 12, mouse 30)
//   dms ipc call scene preview snow         (or any other kind in skies.js, all, beat, game, off)
Item {
    id: root

    // Set by Dux.
    property string pluginId: "wallpaperScene"
    property var pluginService: null

    readonly property var effects: ["light", "depth", "motion", "weather", ...Object.keys(Skies.effects)]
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
    Binding { target: Scene; property: "fps"; value: Math.max(1, root.setting("fps", 16)) }
    Binding { target: Scene; property: "windowFps"; value: Math.min(Scene.fps, Math.max(1, root.setting("windowFps", 8))) }
    Binding { target: Scene; property: "mouseFps"; value: Math.max(1, root.setting("mouseFps", 30)) }
    Binding { target: Game; property: "pretend"; value: Scene.preview === "game" }
    Component.onDestruction: Scene.wanted = ""
    // Whether cards stand behind somebody was also an effect once; now only each card says so.
    Component.onCompleted: {
        const wallpaper = Scene.of(Scene.largest)?.wallpaper ?? "";
        if (Scene.on(wallpaper, "behind"))
            return;
        for (const card of SettingsData.desktopWidgetInstances.filter(i => i.config?.behind))
            SettingsData.updateDesktopWidgetInstanceConfig(card.id, { behind: false });
        const chosen = JSON.parse(JSON.stringify(Scene.chosen));
        delete chosen[wallpaper]?.behind;
        pluginService.savePluginData(pluginId, "chosen", chosen);
        pluginService.savePluginData(pluginId, "behind", undefined);
    }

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
        function fps(which: string, value: int): string {
            const keys = { desktop: "fps", window: "windowFps", mouse: "mouseFps" };
            if (!keys[which] || value < 1 || value > 60)
                return "scene fps desktop|window|mouse 1..60";
            if (which === "window")
                value = Math.min(value, Scene.fps);
            root.pluginService?.savePluginData?.(root.pluginId, keys[which], value);
            root.revision++;
            return which + " " + value + " fps";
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
                fps: Scene.fps, windowFps: Scene.windowFps, mouseFps: Scene.mouseFps,
                screens: Scene.scenes.filter(s => s.active).map(s => ({ name: s.name, layers: s.inLayers, lit: s.lit, still: s.still, rate: s.rate, moves: s.subjects.map(p => p.moves), lean: [s.lean.x, s.lean.y] })) });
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

    readonly property var screens: Quickshell.screens.filter(s => Scene.shows(s.name))
    Variants {
        model: root.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property var scene: Scene.of(modelData.name)
            screen: modelData
            visible: scene !== null && (scene.inLayers || scene.code !== "" || scene.on("weather") && stage.kind !== "") && !stacking.renewing
            color: "transparent"
            WlrLayershell.namespace: "dux-scene"
            WlrLayershell.layer: WlrLayer.Background
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }

            mask: Region {} // the mouse is for Pointer.qml

            Binding { target: window.scene; property: "shown"; value: window.visible && picture.complete }

            // Without layers for this wallpaper there is still the weather.
            Item {
                id: picture
                anchors.fill: parent
                readonly property bool complete: !(window.scene?.inLayers ?? false) || (wall.status === Image.Ready && front.ready)
                opacity: complete ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }

                Layer { id: wall; visible: !own.ready; source: window.scene?.inLayers ? window.scene.file("wall.jpg") : "" }
                Own { id: own; scene: window.scene; part: "back" }
                // One that draws itself also draws the light on it.
                Layer { visible: !own.ready; source: window.scene?.lit ? window.scene.file("light.jpg") : ""; opacity: window.scene?.glow ?? 0 }

                Beam { anchors.fill: parent; scene: window.scene }
                Code {
                    anchors.fill: parent
                    scene: window.scene
                    path: window.scene?.code ? `${Quickshell.env("HOME")}/.config/dms/wallpapers/${window.scene.code}.qml` : ""
                }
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

    Variants {
        model: root.screens
        Pointer { hidden: stacking.renewing }
    }

    Stacking {
        id: stacking
        above: ({ "dux-scene": "quickshell", "dux-scene-mouse": "dms:desktop-input" })
    }
}
