import QtQuick
import "../../../widgets-shared"

// Specks of dust that hover in the wallpaper's light, take its colour and glint as they turn. They wander every way,
// so that nobody takes them for snow.
Item {
    id: root
    property var scene: null
    property real time: 0
    property bool day: true
    readonly property color glow: Qt.tint("#fff6ea", Qt.alpha(scene?.lampColor ?? "#ffffff", 0.6))

    function random(index: int, k: int): real {
        const v = Math.sin((index + 1) * 127.1 + k * 311.7) * 43758.5453;
        return v - Math.floor(v);
    }

    Repeater {
        model: root.day ? 120 : 80
        Rectangle {
            required property int index
            // Fixed random numbers per speck.
            readonly property var r: [1, 2, 3, 4, 5, 6].map(k => root.random(index, k))
            // How far through its life; then it starts again where it was.
            readonly property real life: (r[5] + root.time * (0.018 + 0.016 * r[2])) % 1
            readonly property real away: Math.pow(r[0], 0.7) // from the light
            readonly property real around: r[1] * 2 * Math.PI
            readonly property real heading: r[4] * 2 * Math.PI
            x: root.scene.lamp.x + Math.cos(around) * away * root.width * 0.36 + Math.cos(heading) * life * 110 + Math.sin(root.time * (0.16 + 0.2 * r[3]) + around) * 16
            y: root.scene.lamp.y + Math.sin(around) * away * root.height * 0.5 + Math.sin(heading) * life * 70 - life * 30 + Math.sin(root.time * (0.13 + 0.2 * r[2]) + heading) * 14
            width: 2.2 + 3 * r[3] * r[3]
            height: width
            radius: width / 2
            color: root.glow
            opacity: Math.sin(Math.PI * life) * (0.5 + 0.6 * Math.pow(Math.abs(Math.sin(root.time * (0.2 + 0.35 * r[3]) + around)), 4)) * (1 - 0.5 * away) * (root.day ? 1 : 0.8) * (1 + 0.5 * Scene.level)
        }
    }
}
