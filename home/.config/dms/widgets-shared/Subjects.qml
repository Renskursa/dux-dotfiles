import QtQuick

// Whoever stands in front in the wallpaper, on an item as large as the screen.
Item {
    id: root

    property var scene: null
    property bool light: false // the light on them instead
    property bool moving: true
    property bool living: true // hair in the wind and so on, where the wallpaper has it
    property string part: "shape" // of a wallpaper that draws itself
    property real above: -Infinity // only those with a higher z-index
    readonly property var shown: (scene?.objects ?? []).filter(o => o.key !== "far" && o.z > above)
    readonly property bool ready: {
        let loaded = 0;
        for (let i = 0; i < all.count; i++)
            loaded += all.itemAt(i)?.status === Image.Ready ? 1 : 0;
        return loaded === (scene?.subjects.length ?? 0);
    }

    // It draws all of its shapes at once, so for only some of them it is cut to where these are.
    Repeater {
        id: owns
        model: root.shown.length === (root.scene?.subjects.length ?? 0) ? [null] : root.shown.map(o => root.scene.subjects[o.key].box)
        Item {
            required property var modelData
            readonly property alias ready: own.ready
            readonly property rect frame: root.scene?.frame ?? Qt.rect(0, 0, 0, 0)
            readonly property real room: 0.02 // for their hair in the wind
            clip: modelData !== null
            x: modelData ? frame.x + (modelData[0] - room) * frame.width : 0
            y: modelData ? frame.y + (modelData[1] - room) * frame.height : 0
            width: modelData ? (modelData[2] + 2 * room) * frame.width : root.width
            height: modelData ? (modelData[3] + 2 * room) * frame.height : root.height
            Own {
                id: own
                x: -parent.x
                y: -parent.y
                scene: root.moving && root.living && !root.light ? root.scene : null
                part: root.part
            }
        }
    }
    readonly property bool drawn: owns.count > 0 && (owns.itemAt(0)?.ready ?? false)
    Repeater {
        id: all
        model: root.scene?.subjects ?? []
        Item {
            id: subject
            required property var modelData
            required property int index
            readonly property alias status: picture.status
            visible: root.shown.some(o => o.key === String(index))
            readonly property rect frame: root.scene.frame
            readonly property point shift: root.moving ? root.scene.shift : Qt.point(0, 0)
            readonly property var box: modelData.whole ?? modelData.box // the file may reach past the wallpaper
            x: frame.x + box[0] * frame.width + shift.x * modelData.moves[0]
            y: frame.y + box[1] * frame.height + shift.y * modelData.moves[1]
            width: box[2] * frame.width
            height: box[3] * frame.height

            Image {
                id: picture
                anchors.fill: parent
                visible: !root.drawn && !(life.item?.ready ?? false)
                source: root.scene.file(subject.index + (root.light ? "-light.png" : ".png"))
                asynchronous: true
                smooth: true
                mipmap: true
            }
            Loader {
                id: life
                anchors.fill: parent
                active: root.moving && root.living && root.scene.alive && !!subject.modelData.motion && picture.status === Image.Ready
                sourceComponent: Living {
                    scene: root.scene
                    motion: subject.modelData.motion
                    source: picture
                    light: root.light ? 1 : 0
                }
            }
        }
    }
}
