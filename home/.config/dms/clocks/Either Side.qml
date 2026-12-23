import QtQuick
import qs.Common

// Hours on one side and minutes on the other; whoever is in between is the colon.
// instead: digits
// part tuck: Numbers reach behind
// part accent: Hours in the accent colour
// around: -0.9, 0.05, 2.8, 0.8
Item {
    id: root
    property var clock: parent.clock
    readonly property real limit: 0.6
    readonly property rect middle: clock.subject ?? Qt.rect(width * 0.47, 0, width * 0.06, height)
    readonly property real tuck: clock.subject && clock.has("tuck") ? middle.width * 0.1 : 0 // how far they reach behind
    readonly property real before: middle.x + tuck
    readonly property real after: width - middle.x - middle.width + tuck
    readonly property real size: Math.min(height * 0.95, before / hoursAt100.advanceWidth * 100, after / minutesAt100.advanceWidth * 100)

    component Measure: TextMetrics { font { family: Theme.fontFamily; pixelSize: 100; weight: 900; features: ({ "tnum": 1 }) } }
    Measure { id: hoursAt100; text: root.clock.hours }
    Measure { id: minutesAt100; text: root.clock.minutes }

    component Number: Text {
        font { family: Theme.fontFamily; pixelSize: Math.max(1, Math.floor(root.size)); weight: 900; features: ({ "tnum": 1 }) }
        renderType: Text.NativeRendering
        y: (root.height - height) / 2
    }
    Number { id: hours; text: root.clock.hours; color: root.clock.has("accent") ? root.clock.accent : root.clock.text; x: root.before - width }
    Number { id: minutes; text: root.clock.minutes; color: root.clock.text; x: root.width - root.after }
    Text {
        x: root.before - hours.width + root.size * 0.05
        y: root.height / 2 + root.size * 0.42
        // Up to whoever is in between, not on behind them.
        width: Math.max(1, root.middle.x - x)
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 8
        text: root.clock.below
        color: root.clock.text
        font { family: Theme.fontFamily; pixelSize: root.size * 0.085; weight: Font.Medium }
    }
}
