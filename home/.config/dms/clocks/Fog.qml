import QtQuick
import QtQuick.Effects
import qs.Common

// Digits that sink into drifting fog.
// instead: digits
// part fog: Digits sink into fog
// part drift: Fog drifts
Item {
    id: root
    property var clock: parent.clock
    readonly property bool moving: clock.has("fog") && clock.has("drift")
    readonly property real limit: 0.6

    Text {
        id: digits
        anchors.fill: parent
        visible: false
        layer.enabled: true
        text: root.clock.hours + ":" + root.clock.minutes
        color: root.clock.accent
        font { family: Theme.fontFamily; pixelSize: 1000; weight: 800 }
        fontSizeMode: Text.Fit
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
    }
    Item {
        id: fog
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: true
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.22; color: "#ffffff" }
                GradientStop { position: 0.62; color: "#30ffffff" }
                GradientStop { position: 0.8; color: "#00ffffff" }
            }
        }
        Repeater {
            model: 3
            Image {
                required property int index
                x: index * width - (root.clock.time * 14) % width
                y: root.height * 0.3
                width: root.width
                height: root.height * 0.6
                source: "../plugins/themesAndWallpaper/wallpaperScene/mist.png"
                opacity: 0.8
            }
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: digits
        autoPaddingEnabled: false
        maskEnabled: root.clock.has("fog")
        maskSource: fog
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Text {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 8
        text: root.clock.below
        color: root.clock.text
        font { family: Theme.fontFamily; pixelSize: root.height * 0.075; weight: Font.Medium }
    }
}
