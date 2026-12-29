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
    serversCard: ["card.servers, card.hosts, card.copy(server)", '(card.servers ?? []).length + " servers"'],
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
