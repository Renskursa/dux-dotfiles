pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import "../widgets-shared"

// Shows itself while a game runs, on a side monitor and above its windows, without ever taking a click.
// It asks the graphics card for numbers only then.
// widget: gamingCard
CardBase {
    id: root

    property real defaultWidth: 300
    property real defaultHeight: 196
    minWidth: 220
    minHeight: 150
    padding: Theme.spacingL
    // Never on top of the game itself.
    shown: (Game.playing && !Game.screens.includes(screenName)) || (summary.running && game !== null) || preview

    readonly property bool preview: Game.pretend || editing
    property var game: null
    property var gpu: null // { temp, load, used, total, watts }
    property int hottest: 0
    property string fault: ""
    property real now: Date.now()
    readonly property real minutes: game ? Math.max(0, (now / 1000 - game.started) / 60) : 0

    function span(minutes: real): string {
        const m = Math.floor(minutes);
        return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60) + " min";
    }

    Connections {
        target: Game
        function onCurrentChanged() {
            if (Game.current) {
                if (root.game?.started !== Game.current.started) {
                    root.fault = "";
                    root.hottest = 0;
                }
                root.game = Game.current;
                root.now = Date.now();
                summary.stop();
            } else if (root.game) {
                root.now = Date.now();
                summary.restart();
            }
        }
    }
    Component.onCompleted: {
        game = Game.current;
        pretend();
    }
    onPreviewChanged: pretend()
    function pretend(): void {
        if (preview && !Game.playing)
            game = { name: Game.pretend ? "Path of Exile 2" : "Your game", appid: "", started: Date.now() / 1000 - 4320 };
    }
    // How long it was, for a moment after it ends.
    Timer {
        id: summary
        interval: 20000
    }
    Timer {
        interval: 15000
        repeat: true
        running: Game.playing
        onTriggered: root.now = Date.now()
    }

    Process {
        running: Game.playing || root.preview
        command: ["sh", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/gamingCard/gpu.sh"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(",").map(Number);
                if (v.length < 5 || !isFinite(v[0]))
                    return;
                root.gpu = { temp: Math.round(v[0]), load: v[1] || 0, used: v[2] / 1024, total: v[3] / 1024, watts: v[4] || 0 };
                root.hottest = Math.max(root.hottest, Math.round(v[0]));
            }
        }
    }
    // NVIDIA's driver reports its errors to the kernel log as "NVRM: Xid ... : 109, ...".
    Process {
        running: Game.playing
        command: ["journalctl", "-k", "-f", "-n", "0", "-o", "cat", "-g", "NVRM: Xid"]
        stdout: SplitParser {
            onRead: line => {
                const code = line.match(/Xid \([^)]*\): (\d+)/)?.[1];
                if (code)
                    root.fault = "Graphics driver error " + code + " at " + new Date().toLocaleTimeString(Qt.locale(), "HH:mm");
            }
        }
    }

    CardTitle {
        id: title
        width: parent.width
        icon: "sports_esports"
        text: (root.game?.name ?? "").replace(/[™®©]/g, "")
        color: root.glass.accent
    }
    Label {
        id: time
        anchors { top: title.bottom; left: parent.left; right: parent.right }
        text: Game.playing || root.preview ? root.span(root.minutes) : "Played " + root.span(root.minutes) + (root.hottest > 0 ? " · up to " + root.hottest + "°C" : "")
        color: Theme.surfaceText
        font.pixelSize: Theme.fontSizeMedium
    }

    Column {
        anchors { left: parent.left; right: parent.right; bottom: fault.visible ? fault.top : parent.bottom; bottomMargin: fault.visible ? Theme.spacingS : 0 }
        spacing: Theme.spacingS

        component Meter: Item {
            id: meter
            property string icon: ""
            property string label: ""
            property string value: ""
            property real part: 0
            property bool alarming: false
            readonly property color ink: alarming ? Theme.error : root.glass.accent
            width: parent.width
            height: 26

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: meter.icon
                size: 20
                color: meter.ink
            }
            Label {
                id: what
                x: 28
                text: meter.label
                color: Theme.surfaceTextMedium
                font.pixelSize: Theme.fontSizeSmall
            }
            Label {
                anchors.right: parent.right
                text: meter.value
                color: meter.alarming ? Theme.error : Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
            }
            Rectangle {
                anchors { left: what.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
                height: 4
                radius: 2
                color: Theme.withAlpha(meter.ink, 0.22)
                Rectangle {
                    height: parent.height
                    radius: 2
                    width: parent.width * Math.max(0, Math.min(1, meter.part))
                    color: meter.ink
                    Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                }
            }
        }

        Meter {
            icon: "device_thermostat"
            label: "Graphics card"
            value: root.gpu ? root.gpu.temp + "°C" : "–"
            part: root.gpu ? (root.gpu.temp - 30) / 60 : 0
            alarming: (root.gpu?.temp ?? 0) >= 85
        }
        Meter {
            icon: "speed"
            visible: !fault.visible || root.height >= 210 // room for the error
            label: "Load"
            value: root.gpu ? root.gpu.load + "% · " + Math.round(root.gpu.watts) + " W" : "–"
            part: (root.gpu?.load ?? 0) / 100
        }
        Meter {
            icon: "memory"
            label: "Video memory"
            value: root.gpu ? root.gpu.used.toFixed(1) + " / " + Math.round(root.gpu.total) + " GB" : "–"
            part: root.gpu ? root.gpu.used / root.gpu.total : 0
            alarming: root.gpu ? root.gpu.used / root.gpu.total > 0.95 : false
        }
    }

    Row {
        id: fault
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: root.fault !== ""
        spacing: Theme.spacingS
        Icon {
            name: "error"
            size: 18
            color: Theme.error
        }
        Label {
            width: parent.width - 18 - parent.spacing
            elide: Text.ElideRight
            text: root.fault
            color: Theme.error
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
