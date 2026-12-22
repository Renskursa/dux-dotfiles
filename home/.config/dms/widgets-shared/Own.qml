import QtQuick

// A wallpaper that draws itself. In scene.json "own" names a QML file next to the pictures. It gets the scene (where the
// picture lies, the time, the mouse) and the part to draw: "back", "front", or "shape" for only whoever stands in front;
// it has the property ready. Until then, and without movement, the still pictures show.
Loader {
    id: root
    required property var scene
    required property string part
    readonly property bool ready: item?.ready ?? false
    active: (scene?.alive ?? false) && !!scene.info.own
    source: active ? scene.file(scene.info.own) : ""
    onLoaded: {
        item.part = part;
        item.scene = Qt.binding(() => root.scene);
    }
}
