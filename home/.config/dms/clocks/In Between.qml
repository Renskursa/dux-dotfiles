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

    component Number: Text {
        height: root.height / 2
        verticalAlignment: Text.AlignVCenter
        font { family: Theme.fontFamily; pixelSize: root.height * 0.56; weight: 800; letterSpacing: -root.height * 0.015 }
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
        text: root.clock.below
        color: root.clock.light
        font { family: Theme.fontFamily; pixelSize: root.height * 0.04; weight: Font.Medium }
    }
}
