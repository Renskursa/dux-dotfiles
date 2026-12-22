import QtQuick
import QtQuick.Effects
import "../../widgets-shared"

// A soft picture that drifts past without end: fog, or the shadows of clouds.
Item {
    id: root

    property string picture: "mist.png"
    property color tint: "#ffffff"
    property real pace: 10      // pixels per second
    property real stretch: 1.4  // width of the picture, in screens
    property bool mirrored: false
    property real time: 0
    clip: true

    readonly property real span: Math.max(1, width * stretch)

    Row {
        x: root.mirrored ? (root.time * root.pace) % root.span - root.span : -((root.time * root.pace) % root.span)
        Repeater {
            model: 1 + Math.ceil(1 / root.stretch)
            Image {
                width: root.span
                height: root.height
                source: root.picture
                mirror: root.mirrored
                smooth: true
                // Coloured once and kept small; it is blurry anyway.
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(1024, 512)
                layer.effect: MultiEffect { autoPaddingEnabled: false; colorization: 1; colorizationColor: root.tint }
            }
        }
    }
}
