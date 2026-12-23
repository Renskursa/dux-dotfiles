import QtQuick
import qs.Common

// The hours behind whoever is in the wallpaper, the minutes in front of them.
// instead: digits
// part behind: Hours stand behind
// part front: Minutes stand in front
// around: -0.8, 0, 1.9, 0.8
Item {
    id: root
    property var clock: parent.clock
    property bool front: parent.front
    readonly property bool twoSided: true
    readonly property real limit: 0.8

    // As large as the height allows, and the hours the width before their right edge.
    readonly property real size: Math.min(height * 0.56, width * 0.54 / Math.max(1, hoursAt100.advanceWidth, minutesAt100.advanceWidth) * 100)
    component Measure: TextMetrics { font { family: Theme.fontFamily; pixelSize: 100; weight: 800 } }
    Measure { id: hoursAt100; text: root.clock.hours }
    Measure { id: minutesAt100; text: root.clock.minutes }

    component Number: Text {
        height: root.height / 2
        verticalAlignment: Text.AlignVCenter
        font { family: Theme.fontFamily; pixelSize: Math.max(1, root.size); weight: 800; letterSpacing: -root.size * 0.027 }
        renderType: Text.NativeRendering
    }
    Number { visible: root.front !== root.clock.has("behind"); text: root.clock.hours; color: root.clock.accent; x: root.width * 0.54 - width }
    Number {
        id: minutes
        visible: root.front === root.clock.has("front")
        anchors { right: parent.right; bottom: parent.bottom }
        text: root.clock.minutes
        color: root.clock.light
    }
    Text {
        visible: root.front
        anchors { right: minutes.left; rightMargin: root.height * 0.04; bottom: parent.bottom; bottomMargin: root.height * 0.09 }
        width: Math.max(1, Math.min(implicitWidth, minutes.x - root.height * 0.04))
        elide: Text.ElideRight
        text: root.clock.below
        color: root.clock.light
        font { family: Theme.fontFamily; pixelSize: root.height * 0.04; weight: Font.Medium }
    }
}
