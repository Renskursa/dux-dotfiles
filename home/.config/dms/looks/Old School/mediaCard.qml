import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "../../widgets-shared"
import "../../widgets-shared/tools/Files.js" as Files
import "Fit.js" as Fit

// The side panel of Old School RuneScape. Three of its tabs are for looking at: the music player, the skills as what this
// computer does, and an inventory of Steam games. The others open what they stand for.
// size: 241, 335
Item {
    id: root
    required property var card
    property string tab: "music"
    property string hint: ""

    readonly property real dpr: card.panel?.devicePixelRatio ?? 1
    readonly property real dot: Fit.dot(width, height, 241, 335, dpr)
    Fonts {}

    function dux(target: string, action: string, more: string): void { Quickshell.execDetached([Proc.dmsBin, "ipc", "call", target, action].concat(more ? [more] : [])); }
    readonly property var tabs: [
        { icon: "combat", text: "Processes", x: 3, go: () => dux("processlist", "toggle", "") },
        { icon: "stats", text: "Skills", page: "stats", x: 38 },
        { icon: "quests", text: "Calendar", x: 71, go: () => dux("dash", "toggle", "overview") },
        { icon: "inventory", text: "Inventory", page: "inventory", x: 104 },
        { icon: "equipment", text: "Themes", x: 137, go: () => dux("themes", "toggle", "") },
        { icon: "prayer", text: "Quick settings", x: 170, go: () => dux("control-center", "toggle", "") },
        { icon: "magic", text: "Launcher", x: 204, go: () => dux("spotlight", "toggle", "") },
        { icon: "clan", text: "Discord", x: 3, go: () => Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "vesktop"]) },
        { icon: "friends", text: "Notifications", x: 38, go: () => dux("notifications", "toggle", "") },
        { icon: "account", text: "Notepad", x: 71, go: () => dux("notepad", "toggle", "") },
        { icon: "logout", text: "Logout", x: 104, go: () => dux("powermenu", "toggle", "") },
        { icon: "settings", text: "Settings", x: 137, go: () => dux("settings", "toggle", "") },
        { icon: "emotes", text: "Clipboard", x: 170, go: () => dux("clipboard", "toggle", "") },
        { icon: "music", text: "Music", page: "music", x: 205 }
    ]

    Item {
        id: panel
        width: 241
        height: 335
        anchors { right: parent.right; bottom: parent.bottom }
        transformOrigin: Item.BottomRight
        scale: root.dot
        // Smaller than the screen's pixels it is drawn in full first, or lines would go missing.
        layer.enabled: root.dot * root.dpr < 1
        layer.smooth: true
        layer.mipmap: true

        Pic { x: 25; y: 37; name: ({ music: "musictab", stats: "skillstab" })[root.tab] ?? "panel" }
        Pic { x: 2; y: 37; name: "sideleft" }
        Pic { x: 212; y: 37; name: "sideright" }
        Pic { name: "tabstop" }
        Pic { y: 298; name: "tabsbottom" }

        Repeater {
            model: root.tabs
            Item {
                id: stone
                required property var modelData
                required property int index
                readonly property int at: index % 7
                readonly property bool low: index > 6
                x: at === 0 ? 0 : 5 + at * 33
                y: low ? 298 : 0
                width: at % 6 ? 33 : 38
                height: 37
                Pic {
                    visible: root.tab === stone.modelData.page || press.pressed
                    x: stone.at % 6 ? -2 : 0
                    name: stone.at === 0 ? (stone.low ? "onbl" : "ontl") : stone.at === 6 ? (stone.low ? "onbr" : "ontr") : "on"
                }
                Pic { x: stone.modelData.x - stone.x; y: stone.low ? 1 : 0; name: stone.modelData.icon }
                MouseArea {
                    id: press
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: stone.modelData.page ? root.tab = stone.modelData.page : stone.modelData.go()
                    onContainsMouseChanged: containsMouse ? tip.show(stone, stone.modelData.text) : tip?.hide(stone)
                }
            }
        }

        Loader {
            x: 25
            y: 37
            width: 190
            height: 261
            sourceComponent: ({ music: music, stats: stats, inventory: inventory })[root.tab]
        }

        // What is under the mouse, as on the skills.
        Rectangle {
            id: tip
            property Item of: null
            property string text: ""
            function show(item: Item, words: string): void {
                text = words;
                of = item;
                const p = item.mapToItem(panel, item.width / 2, item.height);
                x = Math.round(Math.max(2, Math.min(panel.width - width - 2, p.x - width / 2)));
                y = Math.round(p.y + height + 4 > panel.height ? p.y - item.height - height - 2 : p.y + 2);
            }
            function hide(item: Item): void { if (of === item) of = null; }
            visible: of !== null
            z: 9
            width: said.implicitWidth + 7
            height: said.implicitHeight + 3
            color: "#ffffa0"
            border { width: 1; color: "black" }
            Words { id: said; x: 4; y: 1; text: tip.text; color: "black"; shadow: false }
        }
    }

    Component {
        id: music
        Item {
            id: player
            readonly property var mpris: root.card.player.activePlayer
            readonly property var song: root.card.presentation
            readonly property real length: song?.length ?? 0
            property real position: 0
            readonly property bool live: root.card.visible && !root.card.idle
            Timer { interval: 500; repeat: true; triggeredOnStart: true; running: player.live && !(Scene.of(root.card.screenName)?.covered ?? false); onTriggered: player.position = player.mpris?.position ?? 0 }

            component Push: MouseArea {
                id: push
                property string icon
                property string text
                y: 5
                width: 38
                height: 27
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: containsMouse ? tip.show(push, text) : tip?.hide(push)
                Rectangle { anchors.fill: parent; anchors.margins: 3; color: parent.pressed ? "#40000000" : parent.containsMouse ? "#14ffffff" : "transparent" }
                Pic { anchors.centerIn: parent; name: push.icon; opacity: push.enabled ? 1 : 0.4 }
            }
            Push { x: 6; icon: "shuffle"; text: player.mpris?.shuffle ? "Shuffle is on" : "Shuffle is off"; enabled: player.mpris?.shuffleSupported ?? false; onClicked: player.mpris.shuffle = !player.mpris.shuffle; opacity: !enabled || player.mpris.shuffle ? 1 : 0.65 }
            Push { x: 49; icon: "previous"; text: "Previous"; enabled: player.mpris?.canGoPrevious ?? false; onClicked: player.mpris.previous() }
            Push {
                x: 92
                text: player.song?.playing ? "Pause" : "Play"
                enabled: player.mpris?.canTogglePlaying ?? false
                onClicked: player.mpris.togglePlaying()
                Pic { anchors.centerIn: parent; name: player.song?.playing ? "pause" : "play" }
            }
            Push { x: 147; icon: "skip"; text: "Next"; enabled: player.mpris?.canGoNext ?? false; onClicked: player.mpris.next() }

            Words { x: 67; y: 39; width: 98; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.song?.artist || player.song?.identity || "Nothing" }
            MouseArea { x: 64; y: 37; width: 120; height: 20; cursorShape: Qt.PointingHandCursor; onClicked: root.card.openDash() }
            Words { x: small.visible ? 53 : 8; y: 62; width: 184 - x; elide: Text.ElideRight; color: "#33ffff"; text: root.card.idle ? "" : root.card.title }

            // === The words of the song, where they are known: sung in green, still to come in red ===
            readonly property var words: LyricsService.controller
            readonly property bool sings: words.synced && words.lines.length > 0
            Component.onCompleted: LyricsService.addRef()
            Component.onDestruction: LyricsService.removeRef()
            Pic { visible: small.visible; z: -1; name: "musictabcover" }
            // The cover fills the box, or is small by the title when the words are in there.
            Image {
                id: art
                x: 11
                y: 87
                width: 152
                height: 152
                visible: !player.sings
                source: root.card.idle ? "" : player.song?.artUrl ?? ""
                sourceSize: Qt.size(76, 76)
                fillMode: Image.PreserveAspectCrop
                smooth: false
                asynchronous: true
            }
            Rectangle {
                id: small
                visible: player.sings && art.status === Image.Ready
                x: 8
                y: 36
                width: 39
                height: 39
                color: "#0e0e0c"
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: art.source
                    sourceSize: Qt.size(128, 128)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.card.openDash() }
            }
            ListView {
                x: 10
                y: 86
                width: 154
                height: 154
                clip: true
                interactive: false
                visible: player.sings
                model: player.sings ? player.words.lines.length : 0
                currentIndex: player.words.activeIndex
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: 60
                preferredHighlightEnd: 90
                highlightMoveDuration: 350
                delegate: Words {
                    required property int index
                    width: 152
                    x: 3
                    wrapMode: Text.WordWrap
                    text: (player.words.lines[index]?.parts ?? []).map(p => p.x).join(" ").trim() || "~"
                    color: index === player.words.activeIndex ? "#33ffff" : index < player.words.activeIndex ? "#0dc10d" : "#ff0000"
                }
            }
            // === Where the song is ===
            MouseArea {
                id: rail
                x: 167
                y: 103
                width: 16
                height: 122
                readonly property real part: player.length > 0 ? Math.min(1, player.position / player.length) : 0
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (player.mpris?.canSeek && player.length > 0) {
                        player.mpris.position = Math.max(0, Math.min(1, (mouse.y - 8) / (height - 16))) * player.length;
                        player.position = player.mpris.position;
                    }
                }
                Column {
                    y: Math.round(rail.part * (rail.height - height))
                    Pic { name: "thumbtop" }
                    Pic { name: "thumb" }
                    Pic { name: "thumbbottom" }
                }
            }
            Words { y: 243; width: 190; horizontalAlignment: Text.AlignHCenter; visible: player.length > 0; text: root.card.formatTime(player.position) + " / " + root.card.formatTime(player.length) }
        }
    }

    // The highest since Dux was started, for the number below.
    property var best: ({})
    Component {
        id: stats
        Item {
            id: skills
            readonly property var needs: ["cpu", "memory", "disk-rate", "net-rate", "disk", "network", "diskmounts", "system", "processes"]
            Component.onCompleted: DgopService.addRef(needs)
            Component.onDestruction: DgopService.removeRef(needs)
            readonly property var full: DgopService.diskMounts.find(d => d.mount === "/") ?? null
            readonly property var sky: WeatherService.weather
            readonly property var cores: DgopService.perCoreCpuUsage
            // In the order of the tab, row by row: what each is, its unit and how much.
            readonly property var all: [
                ["Processor", "%", DgopService.cpuUsage], ["Free memory", "%", 100 - DgopService.memoryUsage], ["Read from disks", " MB/s", DgopService.diskReadRate / 1e6],
                ["Processor speed", "00 MHz", DgopService.cpuFrequency / 100], ["Download", " MB/s", DgopService.networkRxRate / 1e6], ["Written to disks", " MB/s", DgopService.diskWriteRate / 1e6],
                ["Free disk", "%", 100 - parseFloat(full?.percent ?? "100")], ["Upload", " MB/s", DgopService.networkTxRate / 1e6], ["Windows", "", Niri.windows.length],
                ["Processes", "0", DgopService.processCount / 10], ["Swap", "%", DgopService.totalSwapKB ? 100 * DgopService.usedSwapKB / DgopService.totalSwapKB : 0], ["Outside", " degrees", Math.abs(sky?.temp ?? 0)],
                ["Volume", "%", (AudioService.sink?.audio?.volume ?? 0) * 100], ["Microphone", "%", (AudioService.source?.audio?.volume ?? 0) * 100], ["Processor heat", " degrees", DgopService.cpuTemperature],
                ...Array.from({ length: 9 }, (_, i) => ["Core " + (i + 1), "%", cores[i] ?? 0])
            ].map(s => ({ text: s[0], unit: s[1], now: Math.max(0, Math.min(99, Math.round(s[2]) || 0)) }))
            onAllChanged: {
                const best = Object.assign({}, root.best);
                all.forEach((s, i) => best[i] = Math.max(best[i] ?? 1, s.now));
                root.best = best;
            }
            Repeater {
                model: 24
                MouseArea {
                    id: skill
                    required property int index
                    readonly property var it: skills.all[index]
                    x: index % 3 * 63
                    y: Math.floor(index / 3) * 30 - 1
                    width: 62
                    height: 30
                    hoverEnabled: true
                    onContainsMouseChanged: containsMouse ? tip.show(skill, `${it.text}: ${it.now}${it.unit}`) : tip?.hide(skill)
                    Words { x: 32; y: 6; width: 16; horizontalAlignment: Text.AlignHCenter; face: "Plain 11"; color: "#ffff00"; text: skill.it.now }
                    Words { x: 44; y: 18; width: 16; horizontalAlignment: Text.AlignHCenter; face: "Plain 11"; color: "#ffff00"; text: root.best[skill.index] ?? 1 }
                }
            }
            Words { y: 245; width: 190; horizontalAlignment: Text.AlignHCenter; color: "#ffff00"; face: "Plain 11"; text: "Total level: " + Object.values(root.best).reduce((a, b) => a + b, 0) }
        }
    }

    property var games: []
    Process {
        id: look
        running: root.tab === "inventory"
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/gamesCard/games.py", "28"]
        stdout: StdioCollector { onStreamFinished: { try { root.games = JSON.parse(text); } catch (e) {} } }
    }
    Component {
        id: inventory
        Item {
            Repeater {
                model: root.games
                MouseArea {
                    id: item
                    required property var modelData
                    required property int index
                    x: 14 + index % 4 * 42
                    y: 6 + Math.floor(index / 4) * 36
                    width: 36
                    height: 34
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: containsMouse ? tip.show(item, "Play " + modelData.name) : tip?.hide(item)
                    onClicked: {
                        if (!Game.playing && /^\d+$/.test(modelData.id))
                            Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "steam", "steam://rungameid/" + modelData.id]);
                    }
                    Rectangle { x: 3; y: 3; width: 32; height: 32; color: "#60000000" }
                    Image {
                        x: 2
                        y: 2
                        width: 32
                        height: 32
                        readonly property string file: item.modelData.icon || item.modelData.poster || item.modelData.hero
                        source: file ? Files.url(file) : Qt.resolvedUrl("sprites/inventory.png")
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectCrop
                        smooth: false
                        opacity: item.pressed ? 0.6 : 1
                    }
                    // Hours played, as if it were a stack of them.
                    Words { x: 1; y: -3; face: "Plain 11"; color: "#ffff00"; visible: item.modelData.minutes >= 60; text: Math.round(item.modelData.minutes / 60) }
                }
            }
        }
    }
}
