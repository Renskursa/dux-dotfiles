import QtQuick
import Quickshell.Widgets
import qs.Common

// All of the music card. The other cards go the same way: discordCard, gamesCard, aiCard, serversCard, gamingCard and loginCard, the
// lock screen. What they have in "card" is at the top of their files in ~/.config/dms/widgets, and samples.js next to this names the most useful.
// The next line is how large it has to be at least, on a screen 1080 high:
// size: 300, 110
Item {
    id: root
    required property var card
    readonly property var player: card.player.activePlayer

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.surface, 0.8)
    }
    ClippingRectangle {
        id: cover
        x: 14
        y: 14
        width: height
        height: parent.height - 28
        radius: Theme.cornerRadius / 2
        color: Theme.surfaceVariant
        Image {
            anchors.fill: parent
            source: root.card.presentation?.artUrl ?? ""
            sourceSize.width: 400
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Column {
        anchors { left: cover.right; right: parent.right; margins: 14; verticalCenter: parent.verticalCenter }
        spacing: 4
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.card.idle ? "Nothing playing" : root.card.title
            color: Theme.primary
            font { family: Theme.fontFamily; pixelSize: 22; weight: Font.Bold }
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.card.subtitle
            color: Theme.surfaceText
            font { family: Theme.fontFamily; pixelSize: 15 }
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.player?.togglePlaying()
    }
}
