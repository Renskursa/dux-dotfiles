import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import "../../../../widgets-shared"
import "styles.js" as Styles

// Draws over one screen while its workspaces change, and is not there otherwise: a window that always covers the screen
// would keep games and videos from going straight to it. niri itself keeps the middle of this window on the gap (see
// extras/niri/gap-layers.patch). What is drawn also depends on how far along they are, and that is worked out here with niri's
// own sums: under the fingers during a swipe, on a spring after it and after a key.
PanelWindow {
    id: root

    required property var modelData
    property string style
    property var motion
    property real slowdown: 1
    property real strength: 1
    property bool allowed: true
    property bool preview: false  // shows itself once, over workspaces that stay where they are
    readonly property real span: 2.2 // screens high, as SPAN in shaders/common.glsl: from one gap to the next

    property bool shown: false
    property bool ready: false   // on screen but empty, so that it need not be made when it counts
    property var was: null       // the workspace that was active: { id, idx }
    property double appeared: 0
    readonly property real total: Styles.lasts(motion)

    // Workspaces are counted from the one where this began. The spring:
    property double began: 0
    property real from: 0
    property real goal: 0
    property real push: 0        // how fast the fingers let go
    // The swipe:
    property bool held: false
    property bool swiped: false  // until niri has said where it ended
    property real start: 0
    property real center: 0
    property real least: 0
    property real most: 0
    property var track: null

    property int first: 0        // ms until the first frame, and how many there were: for status
    property int frames: 0
    property string verdict: ""

    screen: modelData
    visible: shown || ready
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: preview ? "dux-gap-preview" : "dux-gap"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    // Past the edges of the screen: a height of its own could not be more than that of the screen.
    readonly property int past: Math.round(modelData.height * (span - 1) / 2)
    margins { top: -past; bottom: -past }

    function wants(): bool {
        return allowed && (Scene.of(modelData.name)?.on("workspaces") ?? true);
    }

    function look(): void {
        const now = Niri.activeWorkspace(modelData.name);
        if (now && was && now.id !== was.id) {
            // Its number may have changed with the same message.
            const steps = now.idx - (Niri.workspaces.find(w => w.id === was.id && w.output === modelData.name)?.idx ?? was.idx);
            if (swiped)
                settle(center + steps);
            else if (steps && wants())
                show(steps);
        }
        was = now ? { id: now.id, idx: now.idx } : null;
    }
    Component.onCompleted: preview ? show(1) : look()
    Connections {
        target: root.preview ? null : Niri
        function onWorkspacesChanged() {
            root.look();
        }
    }

    function appear(): void {
        if (shown)
            return;
        appeared = Date.now();
        frames = 0;
        paint.seed = Math.random();
        paint.travel = paint.open = goal = 0;
        placed = appeared;
    }
    // Where niri is now
    function position(): real {
        return shown && began ? Styles.moved(motion, from, goal, push, (Date.now() - began) / 1000 / slowdown) : paint.travel;
    }
    function spring(to: real, speed: real): void {
        from = position();
        goal = to;
        push = speed;
        began = Date.now();
        held = false;
        place();
        shown = true;
        enough.restart();
    }
    function range(low: real, high: real): void {
        paint.low = Math.min(Math.floor(paint.travel), low);
        paint.high = Math.max(Math.ceil(paint.travel), high);
    }

    function show(steps: int): void {
        appear();
        const to = goal + steps;
        range(to, to);
        spring(to, 0);
    }

    // === Swipes ===
    function touch(): void {
        if (wants())
            ready = true;
    }
    function grab(): void {
        if (!wants() || !was)
            return;
        appear();
        center = goal;
        start = position();
        least = center - (was.idx > 1 ? 1 : 0);
        most = center + (Niri.workspaces.some(w => w.output === modelData.name && w.idx > was.idx) ? 1 : 0);
        range(least, most);
        track = null;
        held = swiped = true;
        began = 0;
        ready = false;
        late.stop();
        enough.stop();
        place();
        shown = true;
    }
    function drag(moved: real, time: real): void {
        track = Styles.follow(track, time, moved, Date.now() / 1000);
    }
    // To where niri will take it; it says so itself a moment later, but not when that is back where it was.
    function release(moved: real, speed: real, coasts: real): void {
        if (!held)
            return;
        const to = Math.round(Math.max(least, Math.min(most, start + coasts)));
        verdict = "to " + (to - center);
        paint.travel = Styles.band(least, most, start + moved);
        held = false;
        spring(to, speed * Styles.give(least, most, start + moved) * slowdown);
        late.restart();
    }
    function drop(): void {
        ready = false;
        if (held)
            settle(center);
    }
    function settle(to: real): void {
        verdict += ", niri " + (to - center);
        swiped = false;
        late.stop();
        if (held || goal !== to)
            spring(to, 0);
    }
    Timer {
        id: late
        interval: 250
        onTriggered: root.settle(root.center)
    }

    property double placed: 0
    function place(): void {
        const before = paint.travel;
        const now = Date.now(), t = held ? 0 : (now - began) / 1000 / slowdown;
        if (held) {
            const finger = Styles.foresee(track, now / 1000);
            paint.travel = Styles.band(least, most, start + finger.at);
            paint.speed = finger.speed;
        } else {
            const at = t => Styles.moved(motion, from, goal, push, t);
            paint.travel = at(t);
            paint.speed = (at(t + 0.004) - at(Math.max(0, t - 0.004))) / 0.008;
        }
        paint.time = (now - appeared) / 1000;
        // Which way it goes is settled when a gap comes in. One that turns around goes back the way it came.
        if (paint.travel !== before && (paint.open < 0.02 || Math.floor(paint.travel) !== Math.floor(before)))
            paint.way = paint.travel < before ? -1 : 1;
        // Never all at once, also when the first of it was missed.
        paint.open = Math.min(Styles.unfolded(paint.travel, paint.low, paint.high), paint.open + (now - placed) / 1000 / slowdown / 0.07);
        placed = now;
        if (t >= total)
            shown = false;
    }

    FrameAnimation {
        running: root.shown
        onTriggered: {
            if (root.frames++ === 0)
                root.first = Date.now() - root.appeared;
            root.place();
        }
    }
    // Without frames, as when the screen goes off, it would stay.
    Timer {
        id: enough
        interval: root.total * root.slowdown * 1000 + 100
        onTriggered: root.shown = false
    }

    // The first time a drawing is used the graphics driver has to get it ready, so that is done before it is needed.
    onStyleChanged: rehearse.restart()
    Timer {
        id: rehearse
        interval: 1500
        running: !root.preview
        onTriggered: root.ready = root.allowed && !root.preview
    }
    Timer {
        interval: 400
        running: root.ready && !root.shown
        onTriggered: root.ready = false
    }

    ShaderEffect {
        id: paint
        property real travel: 0
        property real low: 0
        property real high: 1
        property real way: 1
        property real speed: 0
        property real time: 0
        property real open: 0
        readonly property real off: root.preview ? 0.55 - 1.1 * travel : 0
        property real seed: 0
        readonly property real strength: root.shown ? root.strength : 0
        readonly property size size: Qt.size(width, root.modelData.height)
        readonly property color accent: Theme.primary

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/" + root.style + ".frag.qsb")
        // At half the size and no more than 600 lines: nobody sees that while it moves, and it takes a quarter of the work.
        readonly property int lines: Math.max(1, Math.min(600, Math.round(root.modelData.height * (root.modelData.devicePixelRatio || 1) / 2)))
        layer.enabled: true
        layer.smooth: root.style !== "pixelate"
        layer.textureSize: Qt.size(Math.max(1, Math.round(lines * width / Math.max(1, root.modelData.height))), Math.round(lines * height / Math.max(1, root.modelData.height)))
    }
}
