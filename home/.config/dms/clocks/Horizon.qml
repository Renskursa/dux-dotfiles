import QtQuick
import qs.Common

// The day of the week, rising from behind the mountains. The time stands before them.
// instead: day
// part day: Day on the horizon
// part time: Time
Item {
    id: root
    property var clock: parent.clock
    property bool front: parent.front
    readonly property bool twoSided: true
    readonly property bool far: true
    readonly property real limit: 0.7

    Text {
        visible: !root.front && root.clock.has("day")
        x: parent.width * 0.03
        y: parent.height * 0.05
        // Up to whoever stands on the right, a little behind them.
        readonly property real end: root.clock.subject ? root.clock.subject.x + root.clock.subject.width * 0.45 : 0
        width: (end > parent.width * 0.4 ? Math.min(end, parent.width) : parent.width) - x
        height: parent.height * 0.64
        text: root.clock.day
        color: root.clock.accent
        font { family: Theme.fontFamily; pixelSize: 1000; variableAxes: ({ "wght": 1000, "wdth": 75 }) }
        fontSizeMode: Text.Fit
        minimumPixelSize: 12
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignBottom
        renderType: Text.NativeRendering
    }
    Column {
        visible: root.front && root.clock.has("time")
        x: parent.width * 0.03
        anchors.bottom: parent.bottom
        width: parent.width * 0.94
        Text {
            width: parent.width
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
            text: root.clock.hours + ":" + root.clock.minutes
            color: root.clock.text
            font { family: Theme.fontFamily; pixelSize: root.height * 0.2; weight: Font.DemiBold }
            renderType: Text.NativeRendering
        }
        Text { width: parent.width; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8; text: root.clock.below; color: root.clock.text; font { family: Theme.fontFamily; pixelSize: root.height * 0.055; weight: Font.Medium } }
    }
}
