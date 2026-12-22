import QtQuick
import qs.Services
import qs.Widgets

// The playing album's cover over a card, and the colours Dux takes from it. In its own file: these are
// Dux's inner parts, and if an update moves them the card stays plain glass in the theme's colours.
Item {
    id: root

    property real radius: 0
    readonly property bool shown: MprisController.activePlayer !== null && TrackArtService.resolvedArtUrl !== ""
    readonly property var accent: shown && MediaAccentService.artAccent ? MediaAccentService.readableHighlight : undefined
    readonly property var accentContainer: shown ? MediaAccentService.accentContainer : undefined

    Loader {
        anchors.fill: parent
        active: root.shown
        sourceComponent: MediaArtBackdrop {
            radius: root.radius
            activePlayer: MprisController.activePlayer
            artUrl: TrackArtService.resolvedArtUrl
            artOpacity: 0.35
            surfaceTint: 0
        }
    }
}
