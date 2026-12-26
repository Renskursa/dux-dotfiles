import QtQuick
import QtQuick.Effects
import qs.Common

// The last three games as a triptych: the latest in the middle. Each starts when it is clicked.
// size: 440, 236
Item {
    id: root
    required property var card
    property var under: null // the one under the mouse
    readonly property var about: under ?? card.game

    Fonts {}
    Item {
        width: 440
        height: 236
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)

        component Panel: Item {
            id: panel
            property var game: null
            property bool wide: false
            readonly property bool starting: game !== null && root.card.starting === game.id
            // Round at the top, as its window is.
            Rectangle { id: arch; anchors.fill: parent; topLeftRadius: width / 2; topRightRadius: width / 2; visible: false; layer.enabled: true; layer.smooth: true }
            MultiEffect { anchors.fill: parent; source: picture; autoPaddingEnabled: false; maskEnabled: true; maskSource: arch; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Item {
                id: picture
                anchors.fill: parent
                clip: true
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle { anchors.fill: parent; color: "#1a120d" }
                Piece { anchors.centerIn: parent; visible: art.status !== Image.Ready; name: "sun"; opacity: 0.45 }
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.card.url((panel.wide ? panel.game?.hero || panel.game?.poster : panel.game?.poster || panel.game?.hero) ?? "")
                    sourceSize.width: panel.wide ? 900 : 260
                    fillMode: Image.PreserveAspectCrop
                    verticalAlignment: implicitHeight > implicitWidth ? Image.AlignTop : Image.AlignVCenter // whoever is on a tall one keeps their head
                    asynchronous: true
                    mipmap: true
                    scale: press.containsMouse ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
                }
                // As if under old varnish.
                Rectangle { anchors.fill: parent; color: "#6b3f12"; opacity: press.containsMouse ? 0.06 : 0.2; Behavior on opacity { NumberAnimation { duration: 200 } } }
            }
            Piece {
                anchors.centerIn: parent
                name: "coinplay"
                opacity: panel.starting || press.containsMouse && panel.game ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            MouseArea {
                id: press
                anchors.fill: parent
                enabled: panel.game !== null
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: containsMouse ? root.under = panel.game : root.under === panel.game ? root.under = null : undefined
                onClicked: root.card.start(panel.game)
            }
        }
        Panel { x: 21; y: 41; width: 94; height: 132; game: root.card.games[1] ?? null }
        Panel { x: 325; y: 41; width: 94; height: 132; game: root.card.games[2] ?? null }
        Panel { x: 131; y: 17; width: 178; height: 152; wide: true; game: root.card.game }
        Piece { name: "triptych" }

        Words {
            x: 32
            y: 193
            width: 376 - facts.width - 10
            height: 28
            capitals: true
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
            font { pixelSize: 16; weight: Font.Bold }
            color: "#f3dc9c"
            text: root.about?.name ?? ""
        }
        Words {
            id: facts
            x: 408 - width
            y: 193
            height: 28
            font { pixelSize: 14; italic: true }
            color: "#e8dcc0"
            text: !root.about ? "" : root.card.starting === root.about.id ? "Starting…" : root.about === root.card.game && root.card.playingIt ? "Playing" : [root.card.played(root.about), root.card.when(root.about)].filter(Boolean).join(" · ")
        }
    }
}
