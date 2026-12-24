import QtQuick
import Quickshell.Io
import qs.Services

// Spotify announces a new track with length 0 and corrects it without a change signal, so the shell keeps the 0 and
// hides its seekbars. This asks the player again and hands the shared state the answer, which brings back the dash's
// seekbar too. Gives up after a few tries: live streams have no length.
Item {
    id: root

    required property var player // the card's deck
    readonly property var mpris: player.activePlayer
    readonly property string song: mpris ? mpris.dbusName + "|" + (mpris.metadata?.["mpris:trackid"] ?? "") + "|" + MprisController.stableTitle : ""
    readonly property bool missing: player.live && song !== "" && player.stableLength <= 0
    property int tries: 0

    onSongChanged: tries = 0
    onMissingChanged: tries = 0

    Timer {
        interval: 700
        repeat: true
        running: root.missing && root.tries < 6
        onTriggered: {
            if (query.running)
                return;
            root.tries++;
            query.song = root.song;
            query.command = ["busctl", "--user", "--json=short", "get-property", root.mpris.dbusName, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Metadata"];
            query.running = true;
        }
    }

    Process {
        id: query
        property string song: ""

        stdout: StdioCollector {
            onStreamFinished: {
                if (query.song !== root.song || root.player.stableLength > 0)
                    return;
                try {
                    const seconds = Number(JSON.parse(text).data["mpris:length"]?.data ?? 0) / 1000000;
                    if (seconds > 1)
                        MprisController.activePlayerStableLength = seconds;
                } catch (e) {}
            }
        }
    }
}
