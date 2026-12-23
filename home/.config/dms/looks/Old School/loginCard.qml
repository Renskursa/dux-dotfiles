import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "Fit.js" as Fit

// The login screen of Old School RuneScape. The world is the clock here, and the note plays or pauses the music.
// covers: clock media notifications status power
Item {
    id: root
    required property var card
    readonly property real dpr: card.screen?.devicePixelRatio ?? 1
    // One pixel of the game, a whole number of the screen's: for the wall, which has to fill it, and for the rest.
    readonly property real wall: Math.ceil(Math.max(width * dpr / 789, height * dpr / 532)) / dpr
    readonly property real dot: Fit.dot(width, height, 380, 503, dpr)
    function whole(v: real): real { return Math.round(v * dpr) / dpr; }

    Fonts {}
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var player: MprisController.activePlayer

    Rectangle { anchors.fill: parent; color: "black" }
    // === The gate between two fires ===
    Item {
        x: root.whole((root.width - 789 * root.wall) / 2)
        y: root.whole((root.height - 532 * root.wall) * 0.45)
        scale: root.wall
        transformOrigin: Item.TopLeft
        Pic { name: "loginback" }
        component Fire: Item {
            property int start
            readonly property int frame: (ticks.count + start) % 72
            y: 14
            width: 128
            height: 256
            clip: true
            Pic { name: "fire"; x: -(parent.frame % 12) * 128; y: -Math.floor(parent.frame / 12) * 256 }
        }
        Fire { x: -10 }
        Fire { x: 671; start: 37 }
        Timer {
            id: ticks
            property int count: 0
            interval: 40
            repeat: true
            running: root.visible && !Theme.reduceMotion
            onTriggered: count++
        }
    }

    component Press: MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor }
    component Line: Words { face: "Bold 12"; color: "white"; width: parent.width; horizontalAlignment: Text.AlignHCenter }

    // === The stone ===
    Item {
        width: 360
        height: 340
        x: root.whole((root.width - width * root.dot) / 2)
        y: root.whole((root.height - height * root.dot) * 0.42)
        scale: root.dot
        layer { enabled: root.dot * root.dpr < 1; smooth: true; mipmap: true }
        transformOrigin: Item.TopLeft
        Pic { x: 32; name: "loginlogo" }
        Pic {
            y: 140
            name: "loginbox"
            Line { x: 20; y: 38; width: 320; color: "yellow"; wrapMode: Text.WordWrap; maximumLineCount: root.card.notice ? 3 : 1; elide: Text.ElideRight; text: root.card.opening ? "Loading - please wait." : root.card.busy ? "Connecting to server..." : root.card.notice ? root.card.notice : root.card.failed ? "Invalid credentials." : root.card.message || (root.card.typed ? "Enter your username & password." : "Welcome to Old School RuneScape") }
            Line {
                readonly property int unread: NotificationService.notifications?.length ?? 0
                y: 54
                color: "yellow"
                visible: !root.card.notice
                text: root.card.capsLock ? "Caps Lock is on." : root.card.failed ? "Please try again." : unread ? "You have " + unread + (unread === 1 ? " unread message" : " unread messages") : ""
            }
            Words { x: 70; y: 82; face: "Bold 12"; color: "white"; text: "Login: " + root.card.user }
            Words {
                x: 70
                y: 98
                face: "Bold 12"
                color: "white"
                text: "Password: " + "*".repeat(Math.min(26, root.card.typed))
                Words { x: parent.width; face: "Bold 12"; color: "yellow"; text: "|"; opacity: ticks.count % 25 < 13 ? 1 : 0 }
            }
            component Button: Pic {
                property string text
                signal clicked
                y: 126
                name: "loginbutton"
                Line { y: 13; text: parent.text; color: over.containsMouse ? "yellow" : "white" }
                Press { id: over; hoverEnabled: true; onClicked: parent.clicked() }
            }
            Button { x: 28; text: "Login"; onClicked: root.card.login() }
            Button { x: 185; text: "Cancel"; onClicked: root.card.clear() }
        }
    }

    // === In the corners ===
    Pic {
        x: root.whole(5 * root.dot)
        y: root.whole(root.height - 40 * root.dot)
        scale: root.dot
        layer { enabled: root.dot * root.dpr < 1; smooth: true; mipmap: true }
        transformOrigin: Item.TopLeft
        name: "loginworld"
        Line { y: 4; text: clock.date.toLocaleTimeString(Qt.locale(), SettingsData.use24HourClock ? "HH:mm" : "h:mm AP") }
        Line { y: 18; face: "Plain 11"; text: clock.date.toLocaleDateString(I18n.locale(), "ddd d.M.") }
    }
    Row {
        x: root.whole(root.width - (width + 5) * root.dot)
        y: root.whole(root.height - 40 * root.dot)
        scale: root.dot
        layer { enabled: root.dot * root.dpr < 1; smooth: true; mipmap: true }
        transformOrigin: Item.TopLeft
        spacing: 5
        Pic {
            name: "loginworld"
            Line { y: 11; text: "Quit"; color: quit.containsMouse ? "yellow" : "white" }
            Press { id: quit; hoverEnabled: true; onClicked: root.card.power() }
        }
        Pic {
            visible: root.player !== null
            name: root.player?.isPlaying ? "musicon" : "musicoff"
            Press { onClicked: if (root.player.canTogglePlaying) root.player.togglePlaying() }
        }
    }
}
