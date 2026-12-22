import QtQuick

// Whoever stands in front in the wallpaper, on an item as large as the screen.
Item {
    id: root

    property var scene: null
    property bool light: false // the light on them instead
    property bool moving: true
    property bool living: true // hair in the wind and so on, where the wallpaper has it
    property string part: "shape" // of a wallpaper that draws itself
    readonly property bool ready: {
        let loaded = 0;
        for (let i = 0; i < all.count; i++)
            loaded += all.itemAt(i)?.status === Image.Ready ? 1 : 0;
        return loaded === (scene?.subjects.length ?? 0);
    }

    Own {
        id: own
        scene: root.moving && root.living && !root.light ? root.scene : null
        part: root.part
    }
    Repeater {
        id: all
        model: root.scene?.subjects ?? []
        Item {
            id: subject
            required property var modelData
            required property int index
            readonly property alias status: picture.status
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
                visible: !own.ready && !(life.item?.ready ?? false)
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
