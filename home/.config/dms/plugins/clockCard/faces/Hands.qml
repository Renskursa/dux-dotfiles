import QtQuick
import qs.Common

// A dial with hands.
// part hours: Marks for the hours
// part minutes: Marks for the minutes
Item {
    id: root
    property var clock: null
    readonly property real side: Math.min(width, height)
    readonly property real minute: clock.date.getHours() * 60 + clock.date.getMinutes()

    component Hand: Rectangle {
        property real turn: 0
        property real reach: 0.3
        width: root.side * 0.03
        height: root.side * reach
        radius: width / 2
        x: (root.width - width) / 2
        y: root.height / 2 - height + width / 2
        transform: Rotation { origin.x: width / 2; origin.y: height - width / 2; angle: turn }
    }

    Repeater {
        model: 60
        Rectangle {
            required property int index
            readonly property bool hour: index % 5 === 0
            visible: root.clock.has(hour ? "hours" : "minutes")
            width: root.side * (hour ? 0.016 : 0.006)
            height: root.side * (hour ? 0.055 : 0.03)
            radius: width / 2
            x: (root.width - width) / 2
            y: (root.height - root.side) / 2
            color: root.clock.text
            opacity: hour ? 1 : 0.6
            transform: Rotation { origin.x: width / 2; origin.y: root.side / 2; angle: index * 6 }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height / 2 + root.side * 0.17
        text: root.clock.below
        color: root.clock.text
        font { family: Theme.fontFamily; pixelSize: root.side * 0.05; weight: Font.Medium }
    }
    Hand { color: root.clock.text; reach: 0.27; turn: root.minute / 2 }
    Hand { color: root.clock.accent; reach: 0.42; turn: root.minute * 6 }
    Rectangle {
        anchors.centerIn: parent
        width: root.side * 0.06
        height: width
        radius: width / 2
        color: root.clock.accent
    }
}
