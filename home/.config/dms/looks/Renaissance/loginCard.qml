import QtQuick
import Quickshell
import qs.Common
import qs.Services

// The lock screen: the astrolabe, and below it a shield on which every letter of the password is a drop of wax.
// covers: clock media notifications status power
Item {
    id: root
    required property var card
    readonly property var player: MprisController.activePlayer
    readonly property int unread: NotificationService.notifications?.length ?? 0

    Fonts {}
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Item {
        width: 620
        height: 900
        // On the left, where nobody stands; in the middle of a screen that is too narrow for that.
        readonly property real part: Math.min(root.height * 0.88 / height, root.width * 0.9 / width)
        scale: part
        x: (root.width > root.height * 1.2 ? Math.max(width * part / 2 + 20, root.width * 0.25) : root.width / 2) - width / 2
        y: root.height / 2 - height / 2

        Astrolabe { x: 30; date: clock.date }

        Piece {
            y: 606
            name: "cartouche"

            component Line: Words { x: 80; width: 460; horizontalAlignment: Text.AlignHCenter; color: "#e8dcc0" }
            Line { y: 66; height: 34; capitals: true; font { pixelSize: 25; weight: Font.Bold } color: "#f3dc9c"; text: root.card.user }
            Line {
                y: 100
                height: 22
                font { pixelSize: 17; italic: true }
                color: root.card.failed || root.card.notice || root.card.capsLock ? "#f0a184" : "#e8dcc0"
                text: root.card.opening ? "Welcome" : root.card.busy ? "One moment…" : root.card.notice ? root.card.notice : root.card.failed ? "That is not the password" : root.card.capsLock ? "Caps Lock is on" : root.card.message || "Enter your password"
            }
            Rectangle { x: 150; y: 173; width: 320; height: 1; color: "#cf9f45"; opacity: 0.7 }
            Row {
                id: beads
                anchors.horizontalCenter: parent.horizontalCenter
                y: 136
                spacing: -2
                Repeater {
                    model: Math.min(13, root.card.typed)
                    Piece {
                        name: "bead"
                        NumberAnimation on scale { from: Theme.reduceMotion ? 1 : 1.6; to: 1; duration: 140; easing.type: Easing.OutCubic }
                    }
                }
            }

            // === The music, and the way out ===
            Piece {
                x: 88
                y: 189
                visible: root.player !== null
                name: root.player?.isPlaying ? "coinpause" : "coinplay"
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.player.canTogglePlaying) root.player.togglePlaying() }
            }
            Words { x: 134; y: 189; width: 240; height: 40; visible: root.player !== null; font { pixelSize: 16; italic: true } color: "#e8dcc0"; text: root.player?.trackTitle ?? "" }
            Words { x: 88; y: 189; width: 280; height: 40; visible: root.player === null && root.unread > 0; font { pixelSize: 16; italic: true } color: "#e8dcc0"; text: root.unread + (root.unread === 1 ? " letter has arrived" : " letters have arrived") }
            Words {
                x: 390
                y: 189
                width: 142
                height: 40
                capitals: true
                horizontalAlignment: Text.AlignRight
                font { pixelSize: 15; weight: Font.Bold }
                color: out.containsMouse ? "#fff6d6" : "#cf9f45"
                text: "Power"
                MouseArea { id: out; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.card.power() }
            }
        }
    }
}
