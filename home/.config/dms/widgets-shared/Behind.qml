import QtQuick
import QtQuick.Effects

// Shows its content as if it stood behind whoever is in the wallpaper: it is cut away wherever one of them
// is. dux-depth finds them; without anyone nothing is cut. What would be hidden too much stays in front, such as after a change of wallpaper.
// With far set it also stands behind mountains and houses, before the sky.
Item {
    id: root

    default property alias content: holder.data
    property bool active: true
    property string screenName: ""
    property point at: Qt.point(0, 0) // where this item sits on the screen
    property bool far: false
    property real limit: 0.2          // how much of it may be hidden
    property bool lockScreen: false   // its wallpaper stands still
    property bool empty: false        // nothing to cut

    readonly property var scene: active ? Scene.of(screenName, lockScreen) : null
    readonly property bool skyline: far && (scene?.info?.far ?? false)
    readonly property bool cut: !empty && (scene?.on("behind") ?? false) && ((scene?.subjects.length ?? 0) > 0 || skyline) && front.ready && (!skyline || horizon.status === Image.Ready) && scene.hidden(at.x, at.y, width, height) < limit

    Item {
        id: holder
        anchors.fill: parent
        layer.enabled: root.cut
        layer.smooth: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskInverted: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    Item {
        id: mask
        anchors.fill: parent
        visible: root.cut
        opacity: 0 // with visible: false hair that moves by itself would not have the window drawn again
        clip: true
        layer.enabled: root.cut
        layer.smooth: true

        // The very layers of the wallpaper, so the edges fall on the same pixels.
        Subjects {
            id: front
            x: -root.at.x
            y: -root.at.y
            scene: root.scene
            moving: !root.lockScreen
            living: root.cut && root.scene.hidden(root.at.x, root.at.y, root.width, root.height) > 0
        }
        Image {
            id: horizon
            readonly property rect frame: root.scene?.frame ?? Qt.rect(0, 0, 0, 0)
            x: frame.x - root.at.x
            y: frame.y - root.at.y
            width: frame.width
            height: frame.height
            source: root.skyline ? root.scene.file("far.png") : ""
            asynchronous: true
            smooth: true
            mipmap: true
        }
    }
}
