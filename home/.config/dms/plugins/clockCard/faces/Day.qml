import QtQuick
import qs.Common

// The day of the week as a poster, date and time below.
Item {
    id: root
    property var clock: null

    Text {
        id: day
        width: parent.width
        height: parent.height * 0.74
        text: root.clock.day
        color: root.clock.accent
        font { family: Theme.fontFamily; pixelSize: 1000; variableAxes: ({ "wght": 1000, "wdth": 70 }) }
        fontSizeMode: Text.Fit
        minimumPixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignBottom
        renderType: Text.NativeRendering
    }
    Text {
        anchors { top: day.bottom; horizontalCenter: parent.horizontalCenter }
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 8
        text: [root.clock.hours + ":" + root.clock.minutes, root.clock.below].filter(Boolean).join("   ")
        color: root.clock.text
        font { family: Theme.fontFamily; pixelSize: root.height * 0.13; weight: Font.Medium; letterSpacing: root.height * 0.012 }
    }
}
