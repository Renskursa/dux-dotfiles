import QtQuick
import qs.Common

// The clock. It has clock.hours, .minutes, .day, .date, .below (date and weather), .accent and .text (colours that suit the wallpaper),
// and clock.subject, where whoever is in the wallpaper stands, or null.
// The next line gives it a switch in Customize:
// part date: Date and weather
Item {
    id: root
    property var clock: parent.clock

    Column {
        anchors.verticalCenter: parent.verticalCenter
        Text {
            text: root.clock.hours + ":" + root.clock.minutes
            color: root.clock.accent
            font { family: Theme.fontFamily; pixelSize: root.height * 0.6; weight: Font.Black }
        }
        Text {
            visible: root.clock.has("date")
            text: root.clock.below
            color: root.clock.text
            font { family: Theme.fontFamily; pixelSize: root.height * 0.12 }
        }
    }
}
