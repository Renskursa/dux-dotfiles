import QtQuick
import qs.Common

// Bars over what is withheld, not known yet or about to be replaced. They are drawn from the left, line by line down the page, and
// go off to the right the same way. What is below them takes its opacity from "seen".
Item {
    id: root
    property bool covered: false
    property var bars: [] // x, y, width and height of each
    property color ink: "#0d0d0d"
    property real down: 0 // how far down the page this begins
    property bool arrives: false // comes covered, and is opened at once
    // What is to be said here. "said" is what to show: it changes while the bars are over it.
    property var news: null
    property var said: null

    readonly property bool shut: covered || JSON.stringify(news) !== JSON.stringify(said)
    readonly property real wipe: 24000 / Math.max(10, Themes.option("speed", 100))
    readonly property real each: Themes.option("barStep", 12) // later for each line
    property bool ready: false
    property bool leaving: true
    property real from: 0
    property real at: 0 // 0 is open, 1 is shut
    readonly property real total: wipe + each * Math.max(0, ...bars.map(b => line(b)))
    readonly property real time: total * (leaving ? 1 - at : at)
    readonly property real seen: leaving ? Math.min(1, time / wipe) : at < 1 ? 1 : 0

    function line(bar: var): real {
        return Math.max(0, Math.min(20, (from + bar[1]) / 20));
    }
    function turn(): void {
        if (at === 0 || at === 1) {
            leaving = !shut;
            from = down;
        }
        motion.stop();
        motion.to = shut ? 1 : 0;
        motion.duration = Theme.reduceMotion ? 0 : total * Math.abs(motion.to - at);
        motion.start();
    }
    function renew(): void {
        if (ready && at === 1)
            said = news;
    }
    onShutChanged: if (ready) turn()
    onNewsChanged: renew()
    Component.onCompleted: {
        said = news;
        at = covered || arrives ? 1 : 0;
        leaving = at === 0;
        ready = true;
    }
    NumberAnimation { id: motion; target: root; property: "at"; onFinished: root.renew() }
    // Once everything has its place
    Timer { interval: 30; running: root.arrives; onTriggered: if (!root.shut) root.turn() }

    Repeater {
        model: root.bars.length
        Item {
            id: bar
            required property int index
            readonly property var place: root.bars[index] ?? [0, 0, 0, 0]
            readonly property real done: 1 - Math.pow(1 - Math.max(0, Math.min(1, (root.time - root.each * root.line(place)) / root.wipe)), 3)
            x: place[0]
            y: place[1]
            width: place[2]
            height: place[3]
            visible: root.at > 0
            // Drawn by hand, and so never quite straight
            rotation: (Math.abs(Math.sin((root.from + place[1]) * 12.9 + place[0])) - 0.5) * 0.007 * Themes.option("barTilt", 100)
            transformOrigin: Item.Left
            Rectangle {
                x: root.leaving ? parent.width * bar.done : 0
                width: parent.width * (root.leaving ? 1 - bar.done : bar.done)
                height: parent.height
                antialiasing: true
                color: root.ink
            }
        }
    }
}
