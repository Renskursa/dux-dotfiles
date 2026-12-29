import QtQuick

// A wallpaper that draws itself. In scene.json "own" names a QML file next to the pictures. It gets the scene (where the
// picture lies, the time, the mouse) and the part to draw: "back", "front", or "shape" for only whoever stands in front;
// it has the property ready. Until then, and without movement, the still pictures show.
Loader {
    id: root
    required property var scene
    required property string part
    readonly property bool ready: item?.ready ?? false
    // Not from elsewhere either, as only what lies with the picture was asked about.
    active: (scene?.alive ?? false) && scene.trust === "yes" && /^[^\/]+\.qml$/.test(scene.info.own) && !/\.\./.test(scene.info.at ?? "")
    source: active ? scene.file(scene.info.own) : ""
    onLoaded: {
        item.part = part;
        item.scene = Qt.binding(() => root.scene);
    }
}
