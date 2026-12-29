import QtQuick
import Quickshell.Io
import qs.Common

// A swipe between workspaces, counted as niri does (swipe_tracker.rs and workspace_switch_gesture_* in monitor.rs).
// Positions are in workspaces, speeds in workspaces per second.
Item {
    id: root

    property bool wanted: true
    property string state_: "" // following, or why not: no touchpad, no tool, no access
    property bool natural: true

    signal touched                                             // three fingers are down
    signal began                                               // and go up or down
    signal moved(position: real, time: real)
    signal ended(position: real, speed: real, coasts: real)    // coasts: where it would come to rest
    signal dropped                                             // it was no such swipe after all

    readonly property real travel: 300
    property var sum: null     // [x, y] until it is clear which way they go
    property bool going: false
    property var past: []      // the last 150 ms: { t, d }
    property real position: 0

    function speed(): real {
        const time = past[past.length - 1].t - past[0].t;
        return time > 0 ? past.reduce((all, p) => all + p.d, 0) / time / travel : 0;
    }
    function push(t: real, d: real): void {
        past = past.concat([{ t: t, d: d }]).filter(p => p.t >= t - 0.15);
        position += d / travel;
    }

    function take(line: string): void {
        const [what, ...rest] = line.split(" ");
        switch (what) {
        case "natural":
            state_ = "following";
            natural = rest[0] === "1";
            break;
        case "no":
            state_ = line;
            break;
        case "b":
            sum = [0, 0];
            going = false;
            touched();
            break;
        case "u": {
            const [t, dx, dy] = rest.map(Number), d = natural ? -dy : dy;
            if (sum) {
                sum = [sum[0] + dx, sum[1] + d];
                if (sum[0] * sum[0] + sum[1] * sum[1] < 256)
                    return;
                going = Math.abs(sum[0]) <= Math.abs(sum[1]);
                sum = null;
                past = [];
                position = 0;
                going ? began() : dropped();
            }
            if (going) {
                push(t, d);
                moved(position, Number(rest[0]));
            }
            break;
        }
        case "e":
            if (going) {
                push(Number(rest[0]), 0);
                const v = speed();
                ended(position, v, position - v / (1000 * Math.log(0.997)));
            } else {
                dropped();
            }
            going = false;
            sum = null;
            break;
        }
    }

    Process {
        id: reader
        running: root.wanted
        command: ["python3", "-I", Paths.strip(Qt.resolvedUrl("swipe.py"))]
        stdout: SplitParser {
            onRead: line => root.take(line)
        }
        onExited: code => {
            if (root.going || root.sum)
                root.dropped();
            root.going = false;
            root.sum = null;
            if (code !== 0) {
                root.state_ = "";
                again.restart();
            }
        }
    }
    Timer {
        id: again
        interval: 5000
        onTriggered: reader.running = Qt.binding(() => root.wanted)
    }
}
