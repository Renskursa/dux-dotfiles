import QtQuick
import qs.Common

// The time as people say it, in English.
Item {
    id: root
    property var clock: null

    readonly property var numbers: ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
    readonly property int fives: Math.round(clock.date.getMinutes() / 5)
    readonly property string hour: numbers[(clock.date.getHours() + (fives > 6 ? 1 : 0)) % 12]
    readonly property string part: ["", "five", "ten", "quarter", "twenty", "twenty-five", "half"][fives > 6 ? 12 - fives : fives]
    readonly property var lines: part === "" ? [hour, "o'clock"] : [part + (fives > 6 ? " to" : " past"), hour]

    Column {
        anchors.fill: parent
        Repeater {
            model: root.lines
            Text {
                required property string modelData
                required property int index
                width: root.width
                height: root.height * 0.4
                text: modelData
                color: index === root.lines.indexOf(root.hour) ? root.clock.accent : root.clock.text
                font { family: Theme.fontFamily; pixelSize: root.height * 0.38; weight: Font.Bold; letterSpacing: -root.height * 0.012 }
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
                verticalAlignment: Text.AlignVCenter
                renderType: Text.NativeRendering
            }
        }
        Text {
            width: root.width
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
            text: root.clock.below
            color: root.clock.text
            font { family: Theme.fontFamily; pixelSize: root.height * 0.09; weight: Font.Medium }
        }
    }
}
