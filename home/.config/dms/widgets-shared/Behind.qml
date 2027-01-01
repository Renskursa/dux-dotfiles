import QtQuick
import QtQuick.Effects

// Shows its content at its z-index in the wallpaper: it is cut away wherever something in there with a higher one is (the objects
// of ScreenScene). dux-depth finds them. Without a number of its own a widget is in front of all, or behind whoever is in the
// wallpaper; then what would be hidden too much stays in front, such as after a change of wallpaper.
Item {
    id: root

    default property alias content: inside.data
    property var card: null
    property bool active: card?.pluginData?.behind ?? false
    property string screenName: ""
    property point at: Qt.point(0, 0) // where this item sits on the screen
    property bool far: false          // behind mountains and houses as well, before the sky
    property real limit: 0.2          // how much of it may be hidden
    property bool lockScreen: false   // its wallpaper stands still
    property bool empty: false        // nothing to cut

    readonly property var all: Scene.of(screenName, lockScreen)
    readonly property var chosen: card?.pluginData?.z
    readonly property real zIndex: Number.isFinite(chosen) ? chosen : !active || (all?.hidden(at.x, at.y, width, height) ?? 0) >= limit ? Scene.front : far ? Scene.farthest : Scene.behind
    readonly property var before: all?.objects.filter(o => o.z > zIndex) ?? [] // what covers it
    readonly property var scene: active || before.length > 0 ? all : null
    readonly property bool skyline: before.some(o => o.key === "far")
    readonly property bool cut: !empty && before.length > 0 && front.ready && (!skyline || horizon.status === Image.Ready)

    function over(other: var): bool { // on the same part of the screen
        return screenName === other.screenName && at.x < other.at.x + other.width && other.at.x < at.x + width && at.y < other.at.y + other.height && other.at.y < at.y + height;
    }
    Component.onCompleted: Scene.widgets = Scene.widgets.concat([root])
    Component.onDestruction: Scene.widgets = Scene.widgets.filter(w => w && w !== root)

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

        // What the rules do to it, which are in the workshop
        Item {
            anchors.fill: parent
            opacity: logic.shown
            scale: logic.size
            rotation: logic.turn
            transform: Translate { x: logic.moveX; y: logic.moveY }
            Item { id: inside; anchors.fill: parent }
            Logic { id: logic; anchors.fill: parent; card: root.card; widget: inside }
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
            scene: root.before.length > 0 ? root.all : null
            above: root.zIndex
            moving: !root.lockScreen
            living: root.cut && root.all.hidden(root.at.x, root.at.y, root.width, root.height) > 0
        }
        Image {
            id: horizon
            readonly property rect frame: root.all?.frame ?? Qt.rect(0, 0, 0, 0)
            x: frame.x - root.at.x
            y: frame.y - root.at.y
            width: frame.width
            height: frame.height
            source: root.skyline ? root.all.file("far.png") : ""
            asynchronous: true
            smooth: true
            mipmap: true
        }
    }
}
