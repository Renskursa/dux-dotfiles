import QtQuick

// The turning light of a lighthouse, in both directions. It lies flat, so it is long to the sides and wide towards us.
Item {
    id: root
    property var scene: null
    property point at: Qt.point(0, 0) // where this item sits on the screen
    property real strength: 0.6

    Repeater {
        model: root.scene?.beaming ? 2 : 0
        Image {
            required property int index
            readonly property real angle: root.scene.turn + index * Math.PI
            readonly property real across: Math.cos(angle)
            readonly property real nearer: Math.sin(angle)
            readonly property real down: -0.42 + 0.2 * nearer
            x: root.scene.beam.x - root.at.x
            y: root.scene.beam.y - root.at.y - height / 2
            width: root.scene.full.width * 0.75 * Math.hypot(across, down)
            height: root.scene.full.height * (0.34 + 0.2 * nearer)
            rotation: Math.atan2(down, across) * 180 / Math.PI
            transformOrigin: Item.Left
            source: "beam.png"
            opacity: root.strength * (0.75 + 0.25 * nearer)
            smooth: true
        }
    }
}
