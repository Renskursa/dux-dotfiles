.pragma library

// What one starts from: a small thing that works, with what else there is to use.
var clock = `import QtQuick
import qs.Common

// clock.hours, .minutes, .day, .below (date and weather), .date
// clock.accent, .text (colours that suit the wallpaper)
// clock.subject: where whoever is in the wallpaper stands, or null
// More in the clocks that came with the dotfiles.
Item {
    property var clock: parent.clock

    Text {
        anchors.centerIn: parent
        text: clock.hours + ":" + clock.minutes
        color: clock.accent
        font { family: Theme.fontFamily; pixelSize: parent.height * 0.6; weight: 800 }
    }
}
`;

var wallpaper = `import QtQuick
import qs.Common

// Drawn over the wallpaper, behind whoever stands in it.
// scene.time: seconds; stands still while nobody can see it
// scene.beat: how loud the music is, 0 to 1    scene.lean: the mouse, -1 to 1 (x, y)
// scene.frame: where the picture lies (x, y, width, height)
// Theme.primary, Theme.surfaceText and so on: the colours of the theme
Item {
    id: root
    required property var scene

    Repeater {
        model: 40
        Rectangle {
            required property int index
            readonly property real way: (index * 0.618 + root.scene.time * 0.03) % 1
            x: index * 0.37 % 1 * root.width + 30 * Math.sin(root.scene.time * 0.5 + index)
            y: (1 - way) * root.height
            width: 5
            height: 5
            radius: 2.5
            color: Theme.primary
            opacity: Math.sin(way * Math.PI) * (0.5 + 0.5 * root.scene.beat)
        }
    }
}
`;

// For each card: what it has, and a line of text from it.
var cards = {
    mediaCard: ["card.title, card.subtitle, card.idle, card.presentation, card.player.activePlayer (Quickshell's MprisPlayer), card.openDash()", 'card.idle ? "Nothing playing" : card.title'],
    discordCard: ["card.messages, card.channel, card.hasChannel, card.covered, card.openDiscord()", 'card.hasChannel ? card.messages.length + " messages" : "No channel"'],
    gamesCard: ["card.games, card.game (the last one), card.start(game), card.when(game), card.played(game)", 'card.game?.name ?? "No games"'],
    aiCard: ["card.list (each has name, tool, text, kind), card.working, card.needing", 'card.working + " at work, " + card.needing + " waiting"'],
    serversCard: ["card.servers (each has name, icon, address, up, online, names), card.title, card.hint, card.status(server, hovered), card.press(server)", '(card.servers ?? []).length + " servers"'],
    gamingCard: ["card.game, card.gpu (temp, load, used, total, watts), card.minutes", 'card.game?.name ?? "No game"']
};
function card(id) {
    const [has, line] = cards[id] ?? ["card.pluginData", '""'];
    return `import QtQuick
import qs.Common

// All of the card is drawn here. It has:
// ${has}
// Theme.primary, Theme.surfaceText and so on: the colours of the theme
Item {
    id: root
    required property var card

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.surface, 0.6)
    }
    Text {
        anchors.centerIn: parent
        width: parent.width - 32
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: ${line.replace(/card\./g, "root.card.")}
        color: Theme.primary
        font { family: Theme.fontFamily; pixelSize: 24; weight: 700 }
    }
}
`;
}

// For a widget of your own: what it can start from.
var about = `import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// Drawn on the glass of the widget, whose settings are in a right click on the desktop.
// Theme.primary, Theme.surfaceText and so on: the colours of the theme
// card.unseen: nobody can see it now, so nothing needs to be worked out
`;
var widgets = {
    "New: Text": about + `Item {
    Text {
        anchors.fill: parent
        text: "Change this text.\\nIt can have several lines."
        wrapMode: Text.Wrap
        color: Theme.surfaceText
        font { family: Theme.fontFamily; pixelSize: 20 }
    }
}
`,
    "New: Picture": about.replace("import qs.Common", "import Quickshell.Widgets\nimport qs.Common") + `Item {
    id: root
    required property var card
    // Yours, such as "/home/me/Pictures/cat.jpg"
    property string picture: SessionData.wallpaperPath

    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: -(root.card?.padding ?? 0) // up to the edge of the widget
        radius: root.card?.glass.radius ?? 0
        color: "transparent"
        Image {
            anchors.fill: parent
            source: root.picture ? "file://" + root.picture : ""
            sourceSize.width: 1000
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
}
`,
    "New: Countdown": about + `Item {
    id: root
    property string what: "New Year"
    property date day: new Date(new Date().getFullYear() + 1, 0, 1) // or new Date("2030-06-24")

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Column {
        anchors.centerIn: parent
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.max(0, Math.ceil((root.day - clock.date) / 86400000))
            color: Theme.primary
            font { family: Theme.fontFamily; pixelSize: root.height * 0.5; weight: 800 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "days until " + root.what
            color: Theme.surfaceText
            font { family: Theme.fontFamily; pixelSize: 16 }
        }
    }
}
`,
    "New: Computer": about + `Item {
    id: root
    Component.onCompleted: DgopService.addRef(["cpu", "memory"])
    Component.onDestruction: DgopService.removeRef(["cpu", "memory"])

    Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 10
        Repeater {
            model: [["Processor", DgopService.cpuUsage], ["Memory", DgopService.memoryUsage]]
            Column {
                id: row
                required property var modelData
                width: parent.width
                spacing: 6
                Text {
                    text: row.modelData[0] + "  " + Math.round(row.modelData[1]) + " %"
                    color: Theme.surfaceText
                    font { family: Theme.fontFamily; pixelSize: 16 }
                }
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.withAlpha(Theme.primary, 0.2)
                    Rectangle { width: parent.width * row.modelData[1] / 100; height: 8; radius: 4; color: Theme.primary }
                }
            }
        }
    }
}
`,
    "New: Command": about + `Item {
    id: root
    required property var card
    property string command: "uname -r; uptime -p"
    property int seconds: 10

    Timer {
        interval: root.seconds * 1000
        running: !root.card?.unseen
        repeat: true
        triggeredOnStart: true
        onTriggered: run.running = true
    }
    Process {
        id: run
        command: ["sh", "-c", root.command]
        stdout: StdioCollector { onStreamFinished: answer.text = text.trim() }
    }
    Text {
        id: answer
        anchors.fill: parent
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        color: Theme.surfaceText
        font { family: Theme.monoFontFamily; pixelSize: 14 }
    }
}
`,
    "New: Button": about + `Item {
    id: root
    property string text: "Files"
    property string command: "xdg-open ~"

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.primary
        opacity: mouse.pressed ? 0.7 : mouse.containsMouse ? 0.9 : 1
        Text {
            anchors.centerIn: parent
            text: root.text
            color: Theme.onPrimary
            font { family: Theme.fontFamily; pixelSize: 22; weight: 700 }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["sh", "-c", root.command])
        }
    }
}
`
};
