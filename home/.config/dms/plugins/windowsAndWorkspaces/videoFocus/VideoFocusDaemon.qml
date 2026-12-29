import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../../widgets-shared"

// focus-dim.kdl knows videos by their window's title, but Spotify's only has the song. While it plays a video, the
// browser inside Spotify is a second player with the same process number, and this keeps the window from fading.
// The same for games whose windows have a name of their own, as those from Lutris often do; these also get VRR.
Item {
    id: root

    // Set by Dux.
    property string pluginId: "videoFocus"
    property var pluginService: null

    readonly property bool video: {
        const names = Niri.windows.filter(w => /^spotify$/i.test(w.app_id ?? "")).map(w => "org.mpris.MediaPlayer2.chromium.instance" + w.pid);
        return Mpris.players.values.some(p => p.isPlaying && names.includes(p.dbusName));
    }
    property bool bright: false

    readonly property string games: [...new Set(Game.windows.map(w => w.app_id ?? ""))].filter(a => /^[\x20-\x7e]+$/.test(a)).sort()
        .map(a => "    match app-id=" + JSON.stringify("^" + a.replace(/[^\w ]/g, "\\$&") + "$") + "\n").join("")

    onGamesChanged: file.save()
    onVideoChanged: video ? bright = true : later.restart()
    Component.onCompleted: file.save()
    onBrightChanged: file.save()
    // Between two videos it is gone for a moment.
    Timer {
        id: later
        interval: 3000
        onTriggered: root.bright = root.video
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/niri/video-now.kdl"
        printErrors: false
        function save(): void {
            if (Niri.present)
                setText("// Written by the videoFocus plugin of Dux.\n" + (root.bright ? "window-rule {\n    match app-id=\"(?i)^spotify$\"\n    opacity 1.0\n}\n" : "")
                    + (root.games ? "window-rule {\n" + root.games + "    opacity 1.0\n    variable-refresh-rate true\n    background-effect { blur false; }\n}\n" : ""));
        }
    }
}
