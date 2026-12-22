import QtQuick
import QtQuick.Effects
import qs.Common

// The time as a ring of letters that turns around whoever is in the wallpaper, behind them and in front.
// instead: dots
// part turn: Ring turns
// part tilt: Ring is tilted
// part date: Day in the ring
// around: -0.3, 0, 1.6, 1
Item {
    id: root
    property var clock: parent.clock
    property bool front: parent.front
    readonly property bool twoSided: true
    readonly property bool moving: clock.has("turn")
    readonly property real limit: 1
    readonly property string part: `${clock.hours}:${clock.minutes} ${clock.has("date") ? clock.date.toLocaleDateString(I18n.locale(), "ddd d") + " " : ""}· `.toUpperCase()
    readonly property int timed: clock.hours.length + 3 // letters of the time
    readonly property int count: part.length * Math.round(56 / part.length)
    readonly property real spin: clock.time * 2 * Math.PI / 110

    Item {
        anchors.fill: parent
        rotation: root.clock.has("tilt") ? -16 : 0
        // White letters in front of a white suit need it.
        layer.enabled: root.front
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowBlur: 0.5; shadowOpacity: 0.9; shadowVerticalOffset: 3 }
        Repeater {
            model: root.count
            Text {
                required property int index
                readonly property int place: index % root.part.length
                readonly property real angle: root.spin - index / root.count * 2 * Math.PI
                readonly property real nearer: Math.sin(angle)
                visible: nearer > 0 === root.front
                x: parent.width / 2 * (1 + 0.92 * Math.cos(angle)) - width / 2
                y: parent.height / 2 * (1 + 0.42 * nearer) - height / 2
                text: root.part[place]
                color: place < root.timed ? root.clock.accent : root.clock.text
                opacity: 0.68 + 0.32 * nearer
                font { family: Theme.monoFontFamily; pixelSize: root.width * 0.07; weight: Font.ExtraBold }
                renderType: Text.CurveRendering
                transform: Scale { origin.x: width / 2; origin.y: height / 2; xScale: (0.8 + 0.2 * nearer) * nearer; yScale: 0.8 + 0.2 * nearer }
            }
        }
    }
}
