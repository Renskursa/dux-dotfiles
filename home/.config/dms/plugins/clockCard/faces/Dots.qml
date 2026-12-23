import QtQuick
import qs.Common

// A board of little lamps.
// part unlit: Lamps that are off
Item {
    id: root
    property var clock: null

    // Five by seven lamps per sign, a number per row.
    readonly property var signs: ({ "0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31], "3": [31, 2, 4, 2, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2],
        "5": [31, 16, 30, 1, 1, 17, 14], "6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14], "9": [14, 17, 17, 15, 1, 2, 12], ":": [0, 4, 4, 0, 4, 4, 0] })
    readonly property string time: clock.hours + ":" + clock.minutes
    readonly property real cell: Math.min(width / (time.length * 6 - 1), height * 0.8 / 7)

    Row {
        id: board
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.height * 0.8 - 7 * root.cell) / 2
        spacing: root.cell
        Repeater {
            model: root.time.length
            Grid {
                id: sign
                required property int index
                readonly property var rows: root.signs[root.time[index]] ?? []
                columns: 5
                Repeater {
                    model: 35
                    Item {
                        required property int index
                        readonly property bool on: (sign.rows[Math.floor(index / 5)] >> (4 - index % 5)) & 1
                        width: root.cell
                        height: root.cell
                        Rectangle {
                            anchors.centerIn: parent
                            width: root.cell * 0.78
                            height: width
                            radius: width / 2
                            color: parent.on ? root.clock.accent : root.clock.text
                            opacity: parent.on ? 1 : root.clock.has("unlit") ? 0.07 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.reduceMotion ? 0 : 400 } }
                        }
                    }
                }
            }
        }
    }
    Text {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 8
        text: root.clock.below.toUpperCase()
        color: root.clock.text
        font { family: Theme.monoFontFamily; pixelSize: root.height * 0.1; letterSpacing: root.height * 0.03 }
    }
}
