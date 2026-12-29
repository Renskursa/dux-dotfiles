pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import "../widgets-shared"
import "../widgets-shared/tools/Files.js" as Files

// The Steam or Lutris game played last, with its own artwork, and the two before it.
// widget: gamesCard
CardBase {
    id: root

    property real defaultWidth: 420
    property real defaultHeight: 190
    minWidth: 260
    minHeight: 120
    padding: 0
    shown: games.length > 0

    property var games: []
    property string starting: ""
    readonly property var game: games[0] ?? null
    // Lutris only tells the name of what it runs.
    readonly property bool playingIt: Game.playing && (Game.current.appid ? Game.current.appid === game?.id : Game.current.name.replace(/[™®©]/g, "").trim() === game?.name)

    function start(g: var): void {
        const [, lutris, id] = /^(lutris:)?(\d+)$/.exec(g?.id ?? "") ?? [];
        if (!id || starting || Game.playing)
            return;
        starting = g.id;
        waited.restart();
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "sh", "-c", 'command -v "$1" > /dev/null && exec "$1" "$0" || exec xdg-open "$0"', (lutris ?? "steam://") + "rungameid/" + id, lutris ? "lutris" : "steam"]);
    }
    function when(g: var): string {
        const day = d => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
        const days = Math.round((day(new Date()) - day(new Date(g.last * 1000))) / 86400e3);
        return days <= 0 ? "today" : days === 1 ? "yesterday" : days < 14 ? days + " days ago" : days < 60 ? Math.round(days / 7) + " weeks ago" : Math.round(days / 30) + " months ago";
    }
    function played(g: var): string {
        return g.minutes < 1 ? "" : g.minutes < 60 ? g.minutes + " min" : Math.round(g.minutes / 60) + " h";
    }

    Timer {
        id: waited
        interval: 25000
        onTriggered: root.starting = ""
    }
    Connections {
        target: Game
        function onPlayingChanged() {
            root.starting = "";
            again.restart();
        }
    }

    Process {
        id: look
        running: true
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/gamesCard/games.py", "3"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.games = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    // They write play times when a game ends; a slow look now and then covers installs.
    Timer {
        id: again
        interval: 10000
        onTriggered: look.running = true
    }
    Timer {
        interval: 15 * 60000
        repeat: true
        running: !root.unseen
        onTriggered: look.running = true
    }

    function url(path: string): string {
        return path ? Files.url(path) : "";
    }

    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: root.glass.stone ? 7 : 0 // inside its rim
        radius: root.glass.radius
        color: "transparent"

        Image {
            id: hero
            anchors.fill: parent
            source: root.url(root.game?.hero ?? "")
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.height: 620
            opacity: status === Image.Ready ? 0.72 : 0
            Behavior on opacity { NumberAnimation { duration: 400 } }
            // Bright artwork would shine out of a dark desktop; a hint of the theme ties it in.
            layer.enabled: true
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: root.game?.soft ?? false
                blurMax: 48
                blur: 1
                brightness: -0.12 - 0.38 * (root.game?.light ?? 0)
                contrast: 0.12
                colorization: 0.35
                colorizationColor: root.glass.accent
            }
        }
        // Dark towards the words and the posters.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.withAlpha(Theme.hostSurface, 0.05) }
                GradientStop { position: 0.45; color: Theme.withAlpha(Theme.hostSurface, 0.3) }
                GradientStop { position: 1; color: Theme.withAlpha(Theme.hostSurface, 0.92) }
            }
        }
    }

    // === The latest one ===
    Item {
        id: main
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: others.left; margins: Theme.spacingL }

        Image {
            id: logo
            anchors { left: parent.left; bottom: words.top; bottomMargin: Theme.spacingM; top: parent.top }
            width: Math.min(parent.width, 210)
            source: root.url(root.game?.logo ?? "")
            fillMode: Image.PreserveAspectFit
            horizontalAlignment: Image.AlignLeft
            verticalAlignment: Image.AlignBottom
            asynchronous: true
            mipmap: true
            sourceSize.width: 640
            // Dark logos are made for light artwork; here they would vanish.
            layer.enabled: (root.game?.logoLift ?? 0) > 0
            layer.effect: MultiEffect { autoPaddingEnabled: false; brightness: root.game?.logoLift ?? 0 }
        }
        CardTitle {
            anchors { left: parent.left; right: parent.right; bottom: words.top; bottomMargin: Theme.spacingS }
            visible: logo.status !== Image.Ready
            text: root.game?.name ?? ""
            color: Theme.surfaceText
        }

        Row {
            id: words
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: Theme.spacingM

            Rectangle {
                id: play
                width: label.implicitWidth + 44
                height: 34
                radius: root.starting || hover.containsMouse ? Theme.cornerRadiusM : height / 2
                color: hover.pressed ? Qt.darker(root.glass.accent, 1.15) : root.glass.accent
                readonly property color ink: root.glass.readableOn(root.glass.accent)
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Icon {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.playingIt ? "sports_esports" : root.starting ? "hourglass_top" : "play_arrow"
                    filled: true
                    size: 20
                    color: play.ink
                }
                Label {
                    id: label
                    x: 32
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.playingIt ? "Playing" : root.starting ? "Starting" : "Play"
                    color: play.ink
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.start(root.game)
                }
            }
            // Two labels: one text with a line break is only shortened on its last line.
            Column {
                id: facts
                readonly property var about: posterHover.game ?? root.game
                anchors.verticalCenter: parent.verticalCenter
                width: main.width - play.width - parent.spacing

                Label {
                    width: parent.width
                    visible: posterHover.game !== null
                    text: posterHover.game?.name ?? ""
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
                Label {
                    width: parent.width
                    text: facts.about ? [root.played(facts.about), root.when(facts.about)].filter(Boolean).join(" · ") : ""
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
            }
        }
    }

    QtObject {
        id: posterHover
        property var game: null
        // The poster that is left, or replaced, may report later than the one that is entered.
        function leave(g: var): void {
            if (game?.id === g.id)
                game = null;
        }
    }

    // === The two before it ===
    Row {
        id: others
        anchors { right: parent.right; rightMargin: Theme.spacingL; verticalCenter: parent.verticalCenter }
        spacing: Theme.spacingS
        visible: root.width >= 340

        Repeater {
            model: root.games.slice(1, 3)

            ClippingRectangle {
                id: poster
                required property var modelData
                width: Math.round(height * 2 / 3)
                height: Math.min(126, root.height - 2 * Theme.spacingL)
                radius: Theme.cornerRadiusM
                color: Theme.surfaceContainerHigh
                scale: over.containsMouse ? 1.05 : 1
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Icon {
                    anchors.centerIn: parent
                    visible: !poster.modelData.poster && !over.containsMouse
                    name: "sports_esports"
                    size: 34
                    color: Theme.surfaceVariantText
                }
                Image {
                    anchors.fill: parent
                    source: root.url(poster.modelData.poster)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    mipmap: true
                    sourceSize.width: 300
                }
                Rectangle {
                    anchors.fill: parent
                    color: Theme.withAlpha(Theme.hostSurface, 0.45)
                    opacity: over.containsMouse || root.starting === poster.modelData.id ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Icon {
                        anchors.centerIn: parent
                        name: root.starting === poster.modelData.id ? "hourglass_top" : "play_arrow"
                        filled: true
                        size: 34
                        color: Theme.surfaceText
                    }
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: containsMouse ? posterHover.game = poster.modelData : posterHover?.leave(poster.modelData)
                    Component.onDestruction: posterHover?.leave(poster.modelData)
                    onClicked: root.start(poster.modelData)
                }
            }
        }
    }
}
