import QtQuick
import qs.Common
import qs.Services
import "../looks/Old School"

// A plain clock, and parts of Old School RuneScape from the game's own pictures. The time can also be what whoever is in
// the wallpaper says, over a health bar with what is left of the day. The orbs: free memory, volume, free processor and free disk.
// instead: digits
// part time: Clock
// part speech: Time over the head
// part health: Health bar
// part orbs: Orbs
// part xp: Experience
Item {
    id: root
    property var clock: parent.clock
    property bool front: parent.front
    readonly property bool twoSided: true
    readonly property bool moving: true
    readonly property real limit: 1
    readonly property rect frame: clock.scene?.frame ?? Qt.rect(-clock.origin.x, -clock.origin.y, clock.screen?.width ?? 1920, clock.screen?.height ?? 1080)
    // One pixel of the game: a whole number of the screen's.
    readonly property real dpr: clock.screen?.devicePixelRatio ?? 1
    readonly property real dot: Math.max(1, Math.floor((clock.screen?.height ?? 1080) * dpr / 720 + 0.02)) / dpr
    function whole(v: real): real { return Math.round(v * dpr) / dpr; }
    // Over whose head, in parts of the picture.
    readonly property real headX: 0.362
    readonly property real headY: 0.1
    readonly property int passed: clock.date.getHours() * 60 + clock.date.getMinutes()
    visible: front

    Fonts {}
    // What the orbs show is only measured while they are there.
    readonly property var needs: ["cpu", "memory", "diskmounts"]
    Component.onCompleted: if (front) DgopService.addRef(needs)
    Component.onDestruction: if (front) DgopService.removeRef(needs)

    // === Over the head ===
    Item {
        // It goes with the head, by whole pixels of the screen so that it stays sharp.
        readonly property real sharp: root.clock.panel?.devicePixelRatio ?? root.dpr
        readonly property point nod: root.clock.lockScreen ? Qt.point(0, 0) : root.clock.scene?.nod?.(root.headX, root.headY) ?? Qt.point(0, 0)
        x: root.whole(root.frame.x + root.headX * root.frame.width) - root.clock.origin.x + Math.round(nod.x * sharp) / sharp
        y: root.whole(root.frame.y + root.headY * root.frame.height) - root.clock.origin.y + Math.round(nod.y * sharp) / sharp
        scale: root.dot
        Row {
            visible: root.clock.has("speech")
            scale: 3
            transformOrigin: Item.Bottom
            x: -Math.round(width / 2)
            y: -height - (root.clock.has("health") ? 11 : 0)
            Repeater {
                model: Array.from(root.clock.hours + ":" + root.clock.minutes)
                Words {
                    required property string modelData
                    required property int index
                    text: modelData
                    face: "Bold 12"
                    color: "#ffff00"
                    height: 14
                    transform: Translate { y: Math.round(1.5 * Math.sin(root.clock.time * 4 - index * 0.9)) }
                }
            }
        }
        // On the head, as in the game.
        Pic {
            visible: root.clock.has("health")
            scale: 2
            transformOrigin: Item.Bottom
            x: -30
            y: -5
            name: "hpback"
            Pic { name: "hpfront"; width: Math.round(60 * (1 - root.passed / 1440)); fillMode: Image.Pad; horizontalAlignment: Image.AlignLeft }
        }
    }

    // === A plain clock in the empty space on the right ===
    Item {
        id: plain
        visible: root.clock.has("time")
        readonly property real sharp: root.clock.panel?.devicePixelRatio ?? root.dpr
        readonly property real middle: root.frame.x + 0.717 * root.frame.width - root.clock.origin.x
        readonly property real step: Math.max(1, Math.round((root.clock.screen?.height ?? 1080) * sharp / 720)) / sharp
        function centred(width: real): real { return Math.round((middle - width / 2) * sharp) / sharp; }
        y: Math.round((root.frame.y + 0.29 * root.frame.height - root.clock.origin.y) * sharp) / sharp
        Quill { id: time; x: plain.centred(width); size: 7 * plain.step; text: root.clock.hours + ":" + root.clock.minutes }
        Quill {
            x: plain.centred(width)
            y: Math.round(0.9 * time.height * plain.sharp) / plain.sharp
            size: Math.max(1, Math.round(plain.step * plain.sharp * 4 / 3)) / plain.sharp
            color: "#ff981f"
            // The day, and the long date of the language without it and the year.
            readonly property string date: root.clock.date.toLocaleDateString(I18n.locale(), I18n.locale().dateFormat(Locale.LongFormat).replace(/dddd[,\s]*|[,\s]*y+/g, ""))
            text: root.clock.day.charAt(0).toUpperCase() + root.clock.day.slice(1).toLowerCase() + " " + date
        }
    }

    // === In the corner at the top right ===
    Item {
        x: root.whole((root.clock.screen?.width ?? 1920) - 240 * root.dot) - root.clock.origin.x
        y: root.whole(52) - root.clock.origin.y
        width: 236
        height: 205
        scale: root.dot
        transformOrigin: Item.TopLeft

        component Orb: Pic {
            id: orb
            property real value // 0 to 100
            property string fill
            property string icon
            readonly property int shown: Math.max(0, Math.min(100, Math.round(value) || 0))
            visible: root.clock.has("orbs")
            name: "orb"
            Pic { x: 27; y: 4; name: orb.fill }
            // Empties from above.
            Item { x: 27; y: 4; width: 26; height: Math.round(26 * (1 - orb.shown / 100)); clip: true; Pic { name: "orbempty" } }
            Pic { x: 27 + Math.round((26 - width) / 2); y: 4 + Math.round((26 - height) / 2); name: orb.icon }
            Words {
                x: 4
                y: 13
                width: 23
                horizontalAlignment: Text.AlignHCenter
                face: "Plain 11"
                text: orb.shown
                color: Qt.rgba(Math.min(1, 2 - orb.shown / 50), Math.min(1, orb.shown / 50), 0, 1)
            }
        }
        Orb { value: 100 - DgopService.memoryUsage; fill: "orbred"; icon: "heart" }
        Orb { x: 59; value: (AudioService.sink?.audio?.volume ?? 0) * 100; fill: "orbblue"; icon: "prayericon" }
        Orb { x: 118; value: 100 - DgopService.cpuUsage; fill: "orbrun"; icon: "run" }
        Orb { x: 177; value: 100 - parseFloat(DgopService.diskMounts.find(d => d.mount === "/")?.percent ?? "0"); fill: "orbspec"; icon: "spec" }

        // === Experience: a point for every second of the day ===
        Item {
            visible: root.clock.has("xp")
            x: 209
            y: root.clock.has("orbs") ? 28 : -10
            Pic { y: 26; name: "xp" }
            Rectangle {
                x: -114
                y: 11
                width: 112
                height: 29
                color: "#c02e2b23"
                border { width: 1; color: "#5a5245" }
                Rectangle { anchors.fill: parent; anchors.margins: 1; color: "transparent"; border { width: 1; color: "#383023" } }
                Pic { x: -2; y: -4; name: "stats" }
                Words { width: 109; y: 6; horizontalAlignment: Text.AlignRight; face: "Plain 11"; color: "white"; text: (root.passed * 60).toLocaleString(Qt.locale("en_US"), "f", 0) }
            }
            Row {
                id: drop
                property real way: 1
                x: -2 - width
                y: Math.round(150 - 106 * way)
                spacing: 2
                visible: way < 1
                Pic { id: skill; name: "skill" + root.passed % 21 }
                Words { y: 5; face: "Plain 11"; color: "white"; text: "60" }
                NumberAnimation on way { id: drops; running: false; from: 0; to: 1; duration: 2600 }
            }
            readonly property string minute: root.clock.minutes
            onMinuteChanged: if (!Theme.reduceMotion && visible) drops.restart()
        }
    }
}
