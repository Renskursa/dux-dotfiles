pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common

// Every screen's wallpaper in layers (ScreenScene), and what they share: the settings of the scene plugin and
// how loud the music is. Without that plugin, or without layers for a wallpaper, cards just look plain there.
Item {
    id: root

    // Set by the scene plugin: "largest", "all", or names of screens with commas between. Empty is none.
    property string wanted: ""
    // Chosen in Customize: { effect: whether it is on }, and where that is different for one wallpaper, in its "chosen": { wallpaper: the same }
    readonly property var usual: SettingsData.pluginSettings.wallpaperScene ?? {}
    readonly property var chosen: usual.chosen ?? {}
    property string preview: "off"

    // How often the wallpaper is drawn, from the wallpaper scene's settings.
    property int fps: 16         // desktop in view
    property int windowFps: 8    // a window leaves only part of it in sight
    property int mouseFps: 30    // following the pointer

    // Without a wallpaper: what counts for all of them
    function on(wallpaper: string, effect: string): bool {
        return chosen[wallpaper]?.[effect] ?? usual[effect] ?? true;
    }

    // The code of your own that is drawn over a wallpaper: a name in ~/.config/dms/wallpapers
    function code(wallpaper: string): string {
        return usual.code?.[wallpaper] ?? usual.code?.["*"] ?? "";
    }

    // === What is in front of what ===
    // Each object in a wallpaper has a z-index (ScreenScene) and so does each widget (Behind, in its setting "z"); the higher one is
    // in front, and of the same a widget. Without a number of its own a widget has one of these, by its setting "behind".
    readonly property real farthest: 5
    readonly property real behind: 15
    readonly property real front: 30
    property var widgets: [] // every Behind that there is
    function zOf(config: var): real {
        return Number.isFinite(config?.z) ? config.z : config?.behind ? behind : front;
    }

    readonly property var scenes: {
        const found = [];
        for (let i = 0; i < all.count; i++)
            found.push(all.objectAt(i));
        return found.filter(Boolean);
    }
    readonly property string largest: [...Quickshell.screens].sort((a, b) => b.width * b.height - a.width * a.height)[0]?.name ?? ""

    function of(screenName: string, onLock = false): var {
        for (let i = 0; onLock && i < locks.count; i++)
            if (locks.objectAt(i)?.name === screenName)
                return locks.objectAt(i);
        return scenes.find(s => s.name === screenName) ?? null;
    }
    function shows(screenName: string): bool {
        return screenName !== "" && (wanted === "all" || (wanted === "largest" ? screenName === largest : wanted.split(",").map(n => n.trim()).includes(screenName)));
    }

    Instantiator {
        id: all
        model: Quickshell.screens
        ScreenScene {
            required property var modelData
            screen: modelData
        }
    }

    // The lock screen, when it does not just show the same.
    Instantiator {
        id: locks
        active: !!SettingsData?.lockScreenWallpaperPath || !!SettingsData?.lockScreenWallpaperFillMode
        model: Quickshell.screens
        ScreenScene {
            required property var modelData
            screen: modelData
            lockScreen: true
        }
    }

    // dux-depth touches this file when it has made something.
    signal made
    FileView {
        path: Quickshell.env("HOME") + "/.local/share/dux-depth/made"
        printErrors: false
        watchChanges: true
        onFileChanged: root.made()
    }

    // === Music ===
    property real level: 0
    readonly property bool pretendBeat: preview === "beat"
    readonly property bool listening: !pretendBeat && scenes.some(s => s.lit && !s.still) && Mpris.players.values.some(p => p.isPlaying)
    property real loudness: 0

    // A beat is bass that stands out from the last few seconds, so quiet and loud songs light up alike.
    function hear(bass: real): void {
        loudness += (bass - loudness) * 0.03;
        const beat = Math.max(0, Math.min(1, (bass - loudness * 0.7) / Math.max(0.25, 1 - loudness * 0.7)));
        const goal = 0.12 * loudness + 0.88 * beat;
        level += (goal - level) * (goal > level ? 0.45 : 0.11);
    }

    Process {
        running: root.listening
        command: ["sh", "-c", 'exec cava -p "$0" < /dev/null', Quickshell.env("HOME") + "/.config/dms/widgets-shared/cava.conf"]
        // Without this cava asks for a tiny buffer, which can crackle.
        environment: ({ "PIPEWIRE_LATENCY": "2400/48000", "PULSE_LATENCY_MSEC": "50" })
        stdout: SplitParser {
            onRead: line => {
                const bars = line.split(";").map(Number);
                if (bars.length >= 2 && isFinite(bars[0]) && isFinite(bars[1]) && root.listening)
                    root.hear(Math.max(bars[0], bars[1]) / 100);
            }
        }
    }

    Timer {
        interval: 33
        repeat: true
        running: root.pretendBeat || (!root.listening && root.level > 0)
        property int tick: 0
        onTriggered: {
            if (root.pretendBeat)
                root.hear(tick++ % 16 < 3 ? 0.95 : 0.15);
            else
                root.level = root.level < 0.01 ? 0 : root.level * 0.9;
        }
    }
}
