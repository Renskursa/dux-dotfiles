import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Common

// A neon sign on the roofs, behind the houses. It flickers when the minute changes.
// instead: digits
// part glow: Glow
// part flicker: Flickers every minute
Item {
    id: root
    property var clock: parent.clock
    readonly property bool far: true
    readonly property real limit: 0.6
    readonly property string time: clock.hours + ":" + clock.minutes
    onTimeChanged: if (!Theme.reduceMotion && clock.has("flicker")) flicker.restart()

    // Each sign is one bent tube, 100 wide and 160 high.
    readonly property var tubes: ({
        "0": "M50,0 C85,0 100,35 100,80 C100,125 85,160 50,160 C15,160 0,125 0,80 C0,35 15,0 50,0 Z",
        "1": "M22,34 L64,0 L64,160",
        "2": "M4,46 C4,16 24,0 50,0 C78,0 96,18 96,44 C96,78 58,104 2,160 L100,160",
        "3": "M8,0 L92,0 L46,62 C80,60 100,80 100,110 C100,140 78,160 48,160 C24,160 8,148 0,128",
        "4": "M74,160 L74,0 L0,114 L100,114",
        "5": "M90,0 L18,0 L10,74 C22,62 36,58 50,58 C80,58 100,78 100,108 C100,140 78,160 48,160 C24,160 8,150 0,132",
        "6": "M78,0 C34,22 0,62 0,108 C0,140 20,160 50,160 C80,160 100,140 100,110 C100,80 80,62 50,62 C26,62 6,78 1,100",
        "7": "M0,0 L100,0 L38,160",
        "8": "M50,74 C24,74 8,58 8,37 C8,15 26,0 50,0 C74,0 92,15 92,37 C92,58 76,74 50,74 C20,74 0,92 0,117 C0,143 20,160 50,160 C80,160 100,143 100,117 C100,92 80,74 50,74 Z",
        "9": "M22,160 C66,138 100,98 100,52 C100,20 80,0 50,0 C20,0 0,20 0,50 C0,80 20,98 50,98 C74,98 94,82 99,60",
        ":": "M18,48 L18,50 M18,112 L18,114" })
    // Where each begins. The colon needs less room.
    readonly property var starts: Array.from(time).reduce((all, c) => all.concat(all[all.length - 1] + (c === ":" ? 72 : 136)), [0])
    readonly property real unit: Math.min(width / (starts[time.length] + 40), height / 240) // with room for the glow

    component Sign: Item {
        id: sign
        property color color
        property real thick
        anchors.fill: parent
        Repeater {
            model: root.time.length
            Shape {
                required property int index
                x: (root.width - (root.starts[root.time.length] - 36) * root.unit) / 2 + root.starts[index] * root.unit
                y: 40 * root.unit
                scale: root.unit
                transformOrigin: Item.TopLeft
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: sign.color
                    strokeWidth: sign.thick
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: root.tubes[root.time[index]] ?? "" }
                }
            }
        }
    }
    Item {
        id: lamp
        anchors.fill: parent
        Sign {
            color: "#ff2f8f"
            thick: 20
            visible: root.clock.has("glow")
            layer.enabled: true
            layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blurMax: 64; blur: 1; brightness: 0.15 }
        }
        Sign { color: "#ff3d9a"; thick: 9 }
        Sign { color: "#ffe6f2"; thick: 4 }
        SequentialAnimation {
            id: flicker
            NumberAnimation { target: lamp; property: "opacity"; to: 0.25; duration: 40 }
            NumberAnimation { target: lamp; property: "opacity"; to: 1; duration: 70 }
            PauseAnimation { duration: 90 }
            NumberAnimation { target: lamp; property: "opacity"; to: 0.5; duration: 30 }
            NumberAnimation { target: lamp; property: "opacity"; to: 1; duration: 160 }
        }
    }
}
