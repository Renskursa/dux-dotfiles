import QtQuick
import qs.Common
import "../plugins/ownCard/clockCard/faces"

// The sun, or at night the moon, on its way across the sky. The time in words stands before it.
// instead: words
// part sun: Sun and moon
// part words: Time in words
Item {
    id: root
    property var clock: parent.clock
    property bool front: parent.front
    readonly property bool twoSided: true
    readonly property bool far: true
    readonly property real limit: 0.6

    readonly property real hour: clock.date.getHours() + clock.date.getMinutes() / 60
    readonly property bool day: hour >= 6 && hour < 20
    readonly property real way: day ? (hour - 6) / 14 : ((hour + 4) % 24) / 10 // 0 rises, 1 sets

    Rectangle {
        visible: !root.front && root.clock.has("sun")
        width: root.height * 0.44
        height: width
        radius: width / 2
        x: root.width * (0.94 - 0.88 * root.way) - width / 2
        y: root.height * (0.98 - 0.72 * Math.sin(root.way * Math.PI)) - height / 2
        color: root.day ? "#d8472b" : "#a5c3c8"
        antialiasing: true
    }
    Words {
        visible: root.front && root.clock.has("words")
        clock: root.clock
        width: root.width * 0.62
        height: root.height * 0.46
        x: root.width * 0.34
        y: root.height * 0.16
    }
}
