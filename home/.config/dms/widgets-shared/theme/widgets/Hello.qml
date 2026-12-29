import QtQuick
import Quickshell
import qs.Common
// The parts that the cards share. Also Scene, which knows the music, the mouse and the wallpaper:
import "../../../../../.config/dms/widgets-shared"

// A widget that is only there with this theme. It goes where "layout" in theme.json has it, with --put.
Item {
    id: root
    required property var card
    readonly property var scene: Scene.of(card?.screenName ?? "")

    Row {
        anchors.centerIn: parent
        spacing: 10
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "favorite"
            size: 24
            color: Theme.primary
            scale: 1 + 0.3 * (root.scene?.beat ?? 0)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Hello " + Quickshell.env("USER")
            color: Theme.surfaceText
            font { family: Theme.fontFamily; pixelSize: 20 }
        }
    }
}
