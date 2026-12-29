import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Services
import "../../../../widgets-shared"

// The mouse on the desktop, for depth. A window of its own, because niri gives no mouse to what is pinned behind the
// workspaces, as the add-on workspaceSlide does with the scene. Right clicks go on to Dux's desktop menu underneath.
PanelWindow {
    id: root

    required property var modelData
    property bool hidden: false
    readonly property var scene: Scene.of(modelData.name)

    screen: modelData
    visible: !hidden && (scene?.leaning ?? false) && typeof PopoutService?.desktopMenu === "function"
    color: "transparent"
    inputOnly: true
    WlrLayershell.namespace: "dux-scene-mouse"
    WlrLayershell.layer: WlrLayer.Background
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.RightButton
        onPositionChanged: mouse => {
            if (root.scene)
                root.scene.pointer = Qt.point(2 * mouse.x / width - 1, 2 * mouse.y / height - 1);
        }
        onClicked: mouse => PopoutService.desktopMenu()?.open(root.screen, mouse.x, mouse.y, false)
    }
}
