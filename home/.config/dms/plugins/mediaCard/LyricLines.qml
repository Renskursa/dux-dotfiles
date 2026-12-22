import QtQuick
import qs.Common
import qs.Modules.DBar.Widgets as BarWidgets

// The lyric that is sung now, on two lines if it is too long for one. Each line is the bar's own, given its half of the words.
// What does not fit on two either is shown in turns.
Item {
    id: root

    required property var controller
    property real pixelSize: Theme.fontSizeMedium
    property bool live: true
    property bool playing: true
    property bool centred: false
    property bool roomy: true // there is space for a second line

    readonly property bool showing: (controller.lines[controller.activeIndex]?.parts ?? []).length > 0
    readonly property real limit: width - 2
    // The same for the whole song, so that the card does not change with every line.
    readonly property bool two: roomy && width > 0 && controller.lines.some(line => (line.parts ?? []).some(part => !part.background && widthOf(part.x) > limit))
    readonly property real lineHeight: Math.ceil(metrics.height)
    implicitHeight: lineHeight * (two ? 2 : 1)

    property var part: null
    property var halves: []
    property int turn: 0 // the bar's line goes by the number and start of a lyric to know a new one
    property bool ready: false // text has no width before

    function widthOf(text: string): real {
        return metrics.advanceWidth(text.replace(/\s*\n\s*/g, " ").trim());
    }

    function split(part: var): var {
        const timed = part.w.length > 0;
        const words = timed ? part.w.map(word => word.x) : /\s/.test(part.x.trim()) ? part.x.match(/\S+\s*/g) : Array.from(part.x);
        if (!two || widthOf(words.join("")) <= limit)
            return [part];
        // Between words, or anywhere in a script without spaces.
        const all = words.map((_, i) => i).slice(1);
        const spaced = all.filter(i => /\s$/.test(words[i - 1]) || /^\s/.test(words[i]));
        const cuts = (spaced.length > 0 ? spaced : all).map(i => ({ at: i, first: widthOf(words.slice(0, i).join("")), second: widthOf(words.slice(i).join("")) })).filter(cut => cut.first <= limit);
        if (cuts.length === 0)
            return [part];
        const longer = cut => Math.max(cut.first, cut.second);
        const fitting = cuts.filter(cut => cut.second <= limit);
        const cut = fitting.length > 0 ? fitting.reduce((best, cut) => longer(cut) < longer(best) ? cut : best) : cuts[cuts.length - 1];
        const half = (from, to) => Object.assign({}, part, { x: words.slice(from, to).join("").trim(), w: part.w.slice(from, to) });
        const first = half(0, cut.at);
        if (timed)
            first.e = Math.min(part.e, part.w[cut.at].t); // its last word ends where the second line begins
        return [first, half(cut.at)];
    }

    function update(again: bool): void {
        if (!ready)
            return;
        const parts = controller.lines[controller.activeIndex]?.parts ?? [];
        const now = controller.shownTime();
        const lead = parts.filter(part => !part.background);
        const next = lead.find(part => now >= part.t && now < part.e) ?? lead[0] ?? parts[0] ?? null;
        if (again || next !== part) {
            part = next;
            halves = next ? split(next) : [];
            turn++;
        }
        for (const line of [top, bottom])
            line.feed();
    }

    onLimitChanged: update(true)
    onTwoChanged: update(true)
    onPixelSizeChanged: update(true)
    Component.onCompleted: {
        ready = true;
        update(true);
    }
    Connections {
        target: root.controller
        function onWordRevisionChanged() {
            root.update(false);
        }
        function onLinesChanged() {
            root.update(true);
        }
    }

    FontMetrics {
        id: metrics
        font: top.font
    }

    component Glide: Behavior {
        enabled: !Theme.reduceMotion
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }

    component Line: BarWidgets.MediaLyricLine {
        id: line
        required property int index
        function feed(): void {
            half.lines = { [root.turn]: { parts: root.halves[index] ? [root.halves[index]] : [] } };
            half.activeIndex = root.turn;
            half.wordRevision++;
        }
        // The old words leave and the new ones arrive in the same item, so it glides over instead of jumping.
        x: root.centred ? Math.max(0, Math.round((width - pageWidth) / 2)) : 0
        Glide on x {}
        width: root.width
        height: root.lineHeight
        maxWidth: root.width
        color: Theme.surfaceText
        font.pixelSize: root.pixelSize
        live: root.live
        playing: root.playing
        sweep: true
        controller: QtObject {
            id: half
            property var lines: ({})
            property int activeIndex: 0
            property int wordRevision: 0
            readonly property bool playing: root.controller?.playing ?? false
            readonly property real rate: root.controller?.rate ?? 1
            function shownTime(): real {
                return root.controller?.shownTime() ?? 0;
            }
        }
    }

    Line {
        id: top
        index: 0
        y: root.halves.length > 1 ? 0 : (root.height - height) / 2
        Glide on y {}
    }
    Line {
        id: bottom
        index: 1
        y: root.lineHeight
    }
}
