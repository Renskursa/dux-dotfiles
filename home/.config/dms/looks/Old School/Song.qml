import QtQuick
import qs.Services
import "../../widgets-shared"

// What is playing, for the looks of the media card.
Item {
    id: root
    required property var card
    readonly property var player: card.player.activePlayer
    readonly property var song: card.presentation
    readonly property string artist: song?.artist || song?.identity || ""
    readonly property real length: song?.length ?? 0
    property real position: 0
    // The words that are sung now, where they are known.
    readonly property var words: LyricsService.controller
    readonly property string line: words.synced && !card.idle ? (words.lines[words.activeIndex]?.parts ?? []).map(p => p.x).join(" ").trim() : ""
    Component.onCompleted: LyricsService.addRef()
    Component.onDestruction: LyricsService.removeRef()
    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.card.visible && !root.card.idle && !(Scene.of(root.card.screenName)?.covered ?? false)
        onTriggered: root.position = root.player?.position ?? 0
    }
}
