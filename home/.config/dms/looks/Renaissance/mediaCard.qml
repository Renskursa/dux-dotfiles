import QtQuick
import qs.Common
import qs.Services
import "../../widgets-shared"

// The song as an altarpiece: its cover is the painting, and what it is called stands below.
// size: 310, 440
Item {
    id: root
    required property var card
    readonly property var mpris: card.player.activePlayer
    readonly property var song: card.presentation
    readonly property real length: song?.length ?? 0
    property real position: 0

    Fonts {}
    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.card.visible && !root.card.idle && !(Scene.of(root.card.screenName)?.covered ?? false)
        onTriggered: root.position = root.mpris?.position ?? 0
    }

    Item {
        width: 310
        height: 440
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)

        Rectangle { x: 53; y: 94; width: 204; height: 204; color: "#1a120d" }
        Piece { x: 105; y: 146; width: 100; height: 100; visible: art.status !== Image.Ready; name: "sun"; opacity: 0.5 }
        Image {
            id: art
            x: 54
            y: 95
            width: 202
            height: 202
            source: root.card.idle ? "" : root.song?.artUrl ?? ""
            sourceSize: Qt.size(404, 404)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Piece { name: "tabernacle" }
        MouseArea { x: 55; y: 96; width: 200; height: 200; cursorShape: Qt.PointingHandCursor; enabled: !root.card.lockScreen; onClicked: root.card.openDash() }

        // === Below ===
        Item {
            x: 36
            y: 316
            width: 238
            height: 104

            Words {
                width: parent.width
                height: 22
                capitals: true
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
                font { pixelSize: 16; weight: Font.Bold }
                color: "#f3dc9c"
                text: root.card.idle ? "Silence" : root.card.title
            }
            // Who made it, or what is sung.
            Words {
                id: below
                readonly property var words: LyricsService.controller
                readonly property string sung: root.card.showLyrics && words?.synced ? (words.lines[words.activeIndex]?.parts ?? []).map(p => p.x).join(" ").trim() : ""
                y: 22
                width: parent.width
                height: 20
                horizontalAlignment: Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11
                font { pixelSize: 15; italic: true }
                color: "#e8dcc0"
                text: sung || (root.card.idle ? "Nothing is playing" : root.song?.artist || root.song?.identity || "")
            }
            Loader {
                active: root.card.showLyrics && !root.card.idle
                sourceComponent: Item {
                    Component.onCompleted: LyricsService.addRef()
                    Component.onDestruction: LyricsService.removeRef()
                }
            }

            // === Where the song is ===
            MouseArea {
                id: rail
                y: 43
                width: parent.width
                height: 18
                visible: root.length > 0
                readonly property real part: root.length > 0 ? Math.max(0, Math.min(1, root.position / root.length)) : 0
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (root.mpris?.canSeek) {
                        root.mpris.position = Math.max(0, Math.min(1, (mouse.x - 34) / (width - 68))) * root.length;
                        root.position = root.mpris.position;
                    }
                }
                Words { height: 18; font.pixelSize: 12; color: "#cdbb90"; text: root.card.formatTime(root.position) }
                Words { anchors.right: parent.right; height: 18; font.pixelSize: 12; color: "#cdbb90"; text: root.card.formatTime(root.length) }
                Rectangle { x: 34; y: 8.5; width: parent.width - 68; height: 1; color: "#8a6a30" }
                Rectangle { x: 34; y: 8; width: (parent.width - 68) * rail.part; height: 2; color: "#efd188" }
                Piece { x: 34 + (rail.width - 68) * rail.part - 7; y: 2; width: 14; height: 14; name: "pin" }
            }

            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -3 }
                spacing: 12
                component Coin: Piece {
                    id: coin
                    signal pressed
                    scale: press.pressed ? 0.92 : press.containsMouse ? 1.08 : 1
                    opacity: enabled ? 1 : 0.45
                    Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 140; easing.type: Easing.OutCubic } }
                    MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: coin.pressed() }
                }
                Coin { name: "coinprevious"; enabled: root.mpris?.canGoPrevious ?? false; onPressed: root.mpris.previous() }
                Coin { name: root.song?.playing ? "coinpause" : "coinplay"; enabled: root.mpris?.canTogglePlaying ?? false; onPressed: root.mpris.togglePlaying() }
                Coin { name: "coinnext"; enabled: root.mpris?.canGoNext ?? false; onPressed: root.mpris.next() }
            }
        }
    }
}
