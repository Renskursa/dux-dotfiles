import QtQuick

// Draws a scene made with livesplash as Dux's wallpaper. scene.json lists what to draw; the shaders lie next to it.
// Dux gives the scene of the screen (where the picture lies, the time, the mouse) and which part is wanted:
//   back: what lies behind the figure   front: the figure and what flies before it   shape: only the figure, to cut things out with
Item {
    id: root

    property var scene: null
    property string part: "back"

    readonly property var splash: scene?.info?.splash ?? null
    readonly property var draws: (splash?.draws ?? []).filter(d => part === "shape" ? d.shape : d.front === (part === "front"))
    readonly property var pictures: (splash?.pictures ?? []).filter(p => draws.some(d => [d.image, d.maps, d.mask, d.list, d.atlas, d.lamp].includes(p.file)))
    readonly property bool ready: {
        let loaded = 0;
        for (let i = 0; i < shown.count; i++)
            loaded += shown.itemAt(i)?.status === Image.Ready ? 1 : 0;
        return splash !== null && loaded === pictures.length;
    }
    function picture(name: var): var {
        return name ? shown.itemAt(pictures.findIndex(p => p.file === name)) : null;
    }

    x: scene?.frame.x ?? 0
    y: scene?.frame.y ?? 0
    width: scene?.frame.width ?? 0
    height: scene?.frame.height ?? 0
    clip: true

    Repeater {
        id: shown
        model: root.pictures
        Image {
            required property var modelData
            visible: false
            asynchronous: true
            mipmap: modelData.mipmap
            source: root.scene.file(modelData.file)
        }
    }

    Repeater {
        model: root.ready ? root.draws : []
        ShaderEffect {
            required property var modelData
            x: modelData.region[0] * root.width
            y: modelData.region[1] * root.height
            width: modelData.region[2] * root.width
            height: modelData.region[3] * root.height
            visible: !modelData.dust || root.scene.on("dust")

            readonly property real phase: root.scene.time % root.splash.loop / root.splash.loop
            readonly property point mouse: root.scene.leaning ? root.scene.lean : Qt.point(0, 0)
            readonly property size full: Qt.size(root.width, root.height)
            readonly property var image: root.picture(modelData.image)
            readonly property var maps: root.picture(modelData.maps)
            readonly property var mask: root.picture(modelData.mask)
            readonly property var list: root.picture(modelData.list)
            readonly property var atlas: root.picture(modelData.atlas)
            readonly property var lamp: root.picture(modelData.lamp)
            readonly property real beat: root.scene.lit ? root.scene.glow : 0
            mesh: GridMesh { resolution: Qt.size(Math.max(1, 4 * modelData.crowd), 1) }
            vertexShader: root.scene.file(modelData.vertex)
            fragmentShader: root.scene.file(modelData.fragment)

            // Fog is soft, so a third of the size is enough for it.
            layer.enabled: modelData.coarse
            layer.smooth: true
            layer.textureSize: Qt.size(Math.ceil(root.width / 3), Math.ceil(root.height / 3))
        }
    }
}
