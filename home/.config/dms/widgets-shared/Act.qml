import QtQuick
import qs.Common

// One thing that a rule does to its widget while it is "on". All rules of a widget add up (Logic.qml).
//   Act { shown: on ? 0.3 : 1 }        also size, turn, moveX, moveY
//   Act { shake: 6 }                   also blink and swell, 0 to 1, over and over
//   Act { redact: "#0d0d0d" }          bars over all of its text
//   Act { tint: "#ff0000"; strength: 0.3 }    Act { say: "Hello"; ink: "#ffffff" }
//   Act { onBegan: Quickshell.execDetached(["notify-send", "Hello"]) }
Item {
    id: act

    property int after: 0 // ms later than the rule
    property string pace: ""
    readonly property var rule: parent
    readonly property bool wanted: rule?.active ?? false
    property bool on: false
    signal began

    property real shown: 1
    property real size: 1
    property real turn: 0
    property real moveX: 0
    property real moveY: 0
    Behavior on shown { Move { pace: act.pace } }
    Behavior on size { Move { pace: act.pace } }
    Behavior on turn { Move { pace: act.pace } }
    Behavior on moveX { Move { pace: act.pace } }
    Behavior on moveY { Move { pace: act.pace } }

    property real shake: 0 // pixels
    property real blink: 0
    property real swell: 0
    property real way: 0
    readonly property real wave: Math.sin(way * 2 * Math.PI)
    NumberAnimation on way {
        running: act.on && (act.shake || act.blink || act.swell) && !Theme.reduceMotion && !(act.rule?.card?.still ?? false)
        from: 0
        to: 1
        duration: (act.shake ? 110 : act.pace === "quick" ? 300 : act.pace === "slow" ? 2400 : 900) * 100 / Math.max(10, Themes.option("speed", 100))
        loops: Animation.Infinite
        onRunningChanged: if (!running) act.way = 0
    }

    property string redact: ""
    property string tint: ""
    property real strength: 0.3
    property string say: ""
    property string ink: "#ffffff"

    anchors.fill: parent
    onWantedChanged: {
        late.stop();
        if (after > 0 && wanted)
            late.start();
        else
            on = wanted;
    }
    onOnChanged: if (on) began()
    Timer { id: late; interval: act.after; onTriggered: act.on = act.wanted }

    Rectangle {
        anchors.fill: parent
        visible: opacity > 0
        radius: act.rule?.card?.glass?.radius ?? 0
        color: act.tint || "transparent"
        opacity: act.on && act.tint ? act.strength : 0
        Behavior on opacity { Move { pace: act.pace } }
    }
    Loader {
        anchors.fill: parent
        active: act.redact !== ""
        sourceComponent: Redacted {
            id: bars
            ink: act.redact
            covered: act.on
            // Where the text is at that moment
            onCoveredChanged: if (covered) bars.bars = act.rule.lines()
        }
    }
    Text {
        anchors.centerIn: parent
        width: parent.width - 16
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        visible: opacity > 0
        opacity: act.on && act.say ? 1 : 0
        Behavior on opacity { Move { pace: act.pace } }
        text: act.say
        color: act.ink
        style: Text.Outline
        styleColor: "#80000000"
        font { family: Theme.fontFamily; pixelSize: Math.max(13, Math.min(32, act.width / 12)); weight: Font.Bold }
    }
}
