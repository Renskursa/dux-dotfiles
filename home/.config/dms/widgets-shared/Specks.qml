import QtQuick

// The dust that was painted into a wallpaper, every speck by itself and on its way with the wind. In scene.json:
//   "specks": { "file": all of them on one sheet, "at": where they are and where they go, "count", "tiles": in a row of the sheet }
ShaderEffect {
    id: root

    required property var scene
    readonly property var specks: scene?.info?.specks ?? null

    visible: pictures.status === Image.Ready && table.status === Image.Ready
    x: scene?.frame.x ?? 0
    y: scene?.frame.y ?? 0
    width: scene?.frame.width ?? 0
    height: scene?.frame.height ?? 0

    Image { id: pictures; visible: false; asynchronous: true; source: root.specks ? root.scene.file(root.specks.file) : "" }
    Image { id: table; visible: false; asynchronous: true; smooth: false; source: root.specks ? root.scene.file(root.specks.at) : "" }
    property var sheet: pictures
    property var places: table
    readonly property real time: (scene?.time ?? 0) % 1280
    readonly property real count: specks?.count ?? 1
    readonly property real tiles: specks?.tiles ?? 1
    readonly property size size: Qt.size(scene?.info?.width ?? 1, scene?.info?.height ?? 1)
    readonly property size full: Qt.size(width, height)
    mesh: GridMesh { resolution: Qt.size(8 * root.count, 1) }
    vertexShader: Qt.resolvedUrl("shaders/specks.vert.qsb")
    fragmentShader: Qt.resolvedUrl("shaders/specks.frag.qsb")
}
