import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import "../../../widgets-shared"

// Asks whether a theme that somebody else made may run its code. Until then its wallpaper is a still picture, and its cards are as usual.
PanelWindow {
    id: root

    required property var daemon
    required property string folder

    color: Theme.withAlpha(Theme.surface, 0.6)
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "dux-question"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(560, parent.width - 48)
        height: inside.height + 64
        radius: Theme.cornerRadiusXL
        color: Theme.surfaceContainer

        Column {
            id: inside
            x: 32
            y: 32
            width: parent.width - 64
            spacing: 16
            Label {
                text: "This theme comes with code"
                font.pixelSize: Theme.fontSizeXLarge * 1.4
                font.weight: Font.Bold
            }
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                text: "The code makes the picture move or draws the clock and cards, but it can also do anything that you can on this computer: read your files, delete them, use the internet. Only let it run if you trust who made it.\n\nIt is in " + root.folder.replace(Quickshell.env("HOME"), "~")
                color: Theme.surfaceVariantText
            }
            Row {
                spacing: 8
                DButton { text: "Do without it"; onClicked: root.daemon.allow(root.folder, false) }
                DButton { text: "Let it run"; variant: "text"; onClicked: root.daemon.allow(root.folder, true) }
            }
        }
    }
}
