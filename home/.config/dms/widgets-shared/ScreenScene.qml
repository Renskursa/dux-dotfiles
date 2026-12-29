import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "tools/Files.js" as Files

// The layers of one screen's wallpaper, as dux-depth made them, and how far they have moved.
Item {
    id: root

    property var screen: null
    property bool lockScreen: false // its own wallpaper, where one is set
    readonly property string name: screen?.name ?? ""
    readonly property size full: Qt.size(screen?.width ?? 0, screen?.height ?? 0)

    readonly property string lockWallpaper: lockScreen ? SettingsData?.lockScreenWallpaperPath ?? "" : ""
    readonly property string wallpaper: lockWallpaper || (SessionData?.getMonitorWallpaperImage?.(name) ?? SessionData?.wallpaperPath ?? "")
    readonly property string fill: (lockScreen ? SettingsData?.lockScreenWallpaperFillMode : "") || (lockWallpaper ? "Fill" : SessionData?.getMonitorWallpaperFillMode?.(name) ?? "Fill")
    // dux-depth picks the same name. A theme has its layers with it. In tiles everything is there many times, so those stay flat.
    readonly property string folder: wallpaper === "" || wallpaper.startsWith("#") || fill.startsWith("Tile") ? ""
        : /\/dux-themes\/[^/]+\/wallpaper\.jpg$/.test(wallpaper) ? wallpaper.replace(/\/[^/]*$/, "")
        : Quickshell.env("HOME") + "/.local/share/dux-depth/" + wallpaper.split("/").pop().replace(/\.[^.]*$/, "") + "-" + Qt.md5(wallpaper).slice(0, 8)
    // { width, height, native: [w, h], at: folder of the files, light: [x, y] or null, color, subjects: [{ box: [x, y, w, h], moves: [x, y] }],
    //   far: whether there is a skyline (far.png), beam: [x, y] of a light that turns like a lighthouse, sky: weather it always has,
    //   specks: dust that was painted into it (Specks.qml), and for a subject its name, whole: the box of its file, motion: how it moves (Living.qml),
    //   own: a wallpaper that draws itself (Own.qml),
    //   cover, tone: rows of digits, how full of subjects each part is and how bright }, places in parts of the picture
    property var info: null
    readonly property var subjects: info?.subjects ?? []

    // What stands before the sky or the wall, with its z-index: 20 for the subjects and 10 for all of the land, or what Customize says
    readonly property var objects: {
        const mine = Scene.chosen[wallpaper]?.z ?? {};
        const found = subjects.map((s, i) => ({ key: String(i), name: s.name ?? (subjects.length > 1 ? `Object ${i + 1}` : "Object"), usual: 20, picture: file(i + ".png") }));
        if (info?.far)
            found.push({ key: "far", name: "All but the sky", usual: 10, picture: "" });
        return found.map(o => Object.assign(o, { chosen: mine[o.key], z: mine[o.key] ?? o.usual }));
    }

    readonly property bool active: !lockScreen && Scene.shows(name) // drawn by the scene plugin
    readonly property bool inLayers: active && info !== null
    readonly property string code: active ? Scene.code(wallpaper) : "" // drawn over it by the scene plugin
    property bool shown: false // set by the scene plugin, once the layers are there
    readonly property bool covered: Niri.covered(name, full.width, full.height)
    readonly property bool still: Game.playing || covered
    readonly property bool shared: Niri.occupied(name) // with a window, which leaves some of it in sight
    readonly property bool lit: inLayers && on("light") && !!info.light

    // Whether an effect is on for this wallpaper.
    function on(effect: string): bool {
        return Scene.on(wallpaper, effect);
    }
    function file(name: string): string {
        return info ? Files.url([folder, info.at, name].filter(Boolean).join("/")) : "";
    }

    // Whether the code that a wallpaper brings may run: "yes", "no" or "ask", which the theme picker then does (Question.qml).
    property string trust: ""
    onInfoChanged: asks()
    function asks(): void {
        trust = "";
        asked.running = false;
        asked.command = [Quickshell.env("HOME") + "/.local/bin/dux-theme", "--code", folder]; // not bound, as that may still be the last one here
        asked.running = !lockScreen && folder !== "";
    }
    Process {
        id: asked
        stdout: StdioCollector { onStreamFinished: root.trust = text.trim() }
    }

    onFolderChanged: info ? info = null : asks()
    FileView {
        id: scene
        path: root.folder ? root.folder + "/scene.json" : ""
        printErrors: false
        onLoaded: {
            try {
                root.info = JSON.parse(text());
            } catch (e) {
                root.info = null;
            }
        }
    }
    Connections {
        target: Scene
        function onMade() {
            scene.reload();
            if (!root.info)
                root.asks();
        }
    }

    // Where the picture lies on the screen; more of it than fits when it fills one of another shape. Then the middle
    // shows, or with "Scrolling" the part that Dux has scrolled to.
    readonly property rect frame: {
        if (!info || fill === "Stretch")
            return Qt.rect(0, 0, full.width, full.height);
        const [w, h] = info.native ?? [info.width, info.height];
        const [x, y] = [full.width / w, full.height / h];
        const dots = CompositorService?.getScreenScale?.(screen) ?? 1;
        const scale = fill === "Pad" ? Math.min(1, x * dots, y * dots) : fill === "Fit" ? Math.min(x, y) : Math.max(x, y);
        const part = fill === "Scrolling" ? SessionData?.getMonitorScrollPosition?.(name) : null;
        return Qt.rect((full.width - w * scale) * (part?.scrollX ?? 50) / 100, (full.height - h * scale) * (part?.scrollY ?? 50) / 100, w * scale, h * scale);
    }

    // How much of a part of the screen is behind somebody, 0 to 1.
    function hidden(x: real, y: real, width: real, height: real): real {
        return average(info?.cover ?? [], x, y, width, height);
    }
    // How bright the wall is there, 0 to 1. Dark if it is not known.
    function tone(x: real, y: real, width: real, height: real): real {
        return average(info?.tone ?? [], x, y, width, height);
    }
    function average(grid: var, x: real, y: real, width: real, height: real): real {
        let sum = 0, count = 0;
        for (let row = 0; row < grid.length; row++) {
            const middle = frame.y + (row + 0.5) / grid.length * frame.height;
            if (middle < y || middle > y + height)
                continue;
            for (let column = 0; column < grid[row].length; column++) {
                const across = frame.x + (column + 0.5) / grid[row].length * frame.width;
                if (across >= x && across <= x + width) {
                    sum += grid[row][column] / 9;
                    count++;
                }
            }
        }
        return count > 0 ? sum / count : 0;
    }

    // === Movement ===
    // One clock for all of it, or each effect would have the screen drawn anew at moments of its own. That is what costs,
    // much more than what is drawn: the rates come from the wallpaper scene's settings.
    readonly property int rate: root.shared ? Scene.windowFps : Scene.fps
    readonly property bool alive: inLayers && on("motion") && (!!info.own || subjects.some(s => s.motion))
    readonly property bool dusty: inLayers && on("dust") && !!info.specks && (alive || !info.own)
    property real time: 40
    property real beat: 0 // Scene.level, taken over with the clock
    Timer {
        id: clock
        property real last: 0
        interval: 1000 / root.rate
        repeat: true
        running: root.rate > 0 && (root.alive || root.dusty || root.beaming || root.code !== "") && !root.still
        onTriggered: {
            const now = Date.now();
            const step = Math.min(2 * interval / 1000, (now - last) / 1000);
            last = now;
            root.time += step;
            root.beat = Scene.level;
            if (root.beaming)
                root.turn = (root.turn + step * 2 * Math.PI / 16) % (2 * Math.PI);
        }
    }

    // What Living.qml draws: the wind, how far the head has turned, and the breath of body and head.
    readonly property real phase: time % 20 / 20 * 2 * Math.PI
    readonly property real tilt: 0.0061 * (Math.sin(2 * phase) + 0.4 * Math.sin(3 * phase + 1))
    readonly property point lift: Qt.point(breath(4 * phase), breath(4 * phase - 0.35))
    function breath(b: real): real {
        return 0.5 - 0.5 * Math.cos(b + 0.4 * Math.sin(b));
    }
    // How far that and the mouse have moved the head, at a place in parts of the picture. For what floats over it.
    function nod(x: real, y: real): point {
        const who = subjects.find(s => s.motion?.head) ?? null;
        if (!who || !inLayers)
            return Qt.point(0, 0);
        const { head, pivot } = who.motion, box = who.whole ?? who.box, size = frame.width / info.width, on = alive ? size : 0;
        const [across, down] = [(x - box[0]) * info.width - pivot[0], (y - box[1]) * info.height - pivot[1]];
        return Qt.point((head[0] * lift.y - down * tilt) * on + shift.x * who.moves[0], (head[1] * lift.y + across * tilt) * on + shift.y * who.moves[1]);
    }

    // === Light ===
    readonly property point lamp: info?.light ? Qt.point(frame.x + info.light[0] * frame.width, frame.y + info.light[1] * frame.height) : Qt.point(full.width / 2, 0)
    // The beam goes round, seen a little from below; both ends of it are drawn by Beam.
    readonly property bool beaming: inLayers && on("beam") && !!info.beam
    readonly property point beam: beaming ? Qt.point(frame.x + info.beam[0] * frame.width, frame.y + info.beam[1] * frame.height) : lamp
    property real turn: 0.6
    readonly property color lampColor: info?.color ?? "#ffffff"
    // Lightning, set by the weather. It lights up the same layers.
    property real flash: 0
    readonly property real glow: Math.max(clock.running ? beat : Scene.level, flash * 0.9)

    // === Depth ===
    // The pointer on the desktop, from -1 to 1; what is drawn follows it softly.
    readonly property bool leaning: inLayers && on("depth") && subjects.some(s => s.moves[0] || s.moves[1])
    property point pointer: Qt.point(0, 0)
    property point lean: Qt.point(0, 0)
    readonly property point shift: leaning ? Qt.point(lean.x * 9, lean.y * 4) : Qt.point(0, 0)

    FrameAnimation {
        running: root.leaning && !root.still && Scene.mouseFps > 0 && Math.abs(root.pointer.x - root.lean.x) + Math.abs(root.pointer.y - root.lean.y) > 0.004
        property real since: 0
        onTriggered: {
            // Not at the full 144 Hz of a screen: each time all of the picture is drawn.
            since += frameTime;
            if (since < 1 / Scene.mouseFps)
                return;
            const k = 1 - Math.exp(-Math.min(since, 0.05) * 6);
            since = 0;
            root.lean = Qt.point(root.lean.x + (root.pointer.x - root.lean.x) * k, root.lean.y + (root.pointer.y - root.lean.y) * k);
        }
    }
}
