import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "../../plugins/ownCard/discordCard/Markup.js" as Markup
import "../../widgets-shared"
import "Fit.js" as Fit

// The chat box of Old School RuneScape. The buttons under it do something close to what they say.
// size: 519, 165
Item {
    id: root
    required property var card
    readonly property bool wantsKeys: card.composer.canSend && !card.composer.releasing && line.visible && (over.hovered || input.activeFocus)

    readonly property real dpr: card.panel?.devicePixelRatio ?? 1
    readonly property real dot: Fit.dot(width, height, 519, 165, dpr)
    Fonts {}
    // Names in fancy letters, as plain ones: the font has no others.
    function plain(name: string): string { return Markup.esc((name ?? "").normalize("NFKC")); }
    function dux(target: string, action: string, more: string): void { Quickshell.execDetached([Proc.dmsBin, "ipc", "call", target, action].concat(more ? [more] : [])); }

    Item {
        id: box
        width: 519
        height: Math.max(165, Math.floor(root.height / root.dot))
        anchors { left: parent.left; bottom: parent.bottom }
        transformOrigin: Item.BottomLeft
        scale: root.dot
        // Smaller than the screen's pixels it is drawn in full first, or lines would go missing.
        layer.enabled: root.dot * root.dpr < 1
        layer.smooth: true
        layer.mipmap: true
        readonly property int paper: height - 23

        Item {
            y: 40
            width: 519
            height: box.paper - 82
            clip: true
            Repeater { model: Math.ceil(parent.height / 120); Pic { required property int index; y: index * 120; name: "chatmiddle" } }
        }
        Pic { name: "chattop" }
        Pic { y: box.paper - 42; name: "chatbottom" }

        // === What is said ===
        Flickable {
            id: list
            x: 10
            y: 7
            width: 484
            height: box.paper - 32
            clip: true
            interactive: false
            contentHeight: Math.max(height, lines.height)
            readonly property real end: contentHeight - height
            property bool pinned: true
            property real goal: 0
            onEndChanged: if (pinned) { glide.stop(); contentY = end; } else contentY = Math.min(contentY, end)
            function by(distance: real): void {
                goal = Math.max(0, Math.min(end, (glide.running ? goal : contentY) + distance));
                pinned = goal >= end - 1;
                glide.restart();
            }
            NumberAnimation { id: glide; target: list; property: "contentY"; to: list.goal; duration: Theme.reduceMotion ? 0 : 180; easing.type: Easing.OutCubic }
            Connections { target: root.card; function onChannelIdChanged() { list.pinned = true; list.contentY = list.end; } }

            Column {
                id: lines
                y: Math.max(0, list.height - height)
                width: list.width
                visible: !root.card.covered
                Repeater {
                    model: ScriptModel { values: root.card.messages.map(m => m.id) }
                    Text {
                        required property string modelData
                        property var message: root.card.entries[modelData]?.message ?? null
                        readonly property var rows: Markup.rows(message?.body ?? [], { mono: "RuneScape Plain 12", code: "#c4b48c", mention: "#d8c795", accent: "#7f0000", onAccent: "#ffffff", cover: "#8a7a55", emoji: 14, bigEmoji: 28, revealed: false })
                        readonly property string said: [
                            message?.reply ? `<font color="#6b5c3c">[to ${root.plain(message.reply.author)}]</font>` : "",
                            rows.map(r => (r.bullet ? Markup.esc(r.bullet) + " " : "") + (r.kind === "code" ? Markup.esc(r.text) : r.html)).join("<br>"),
                            ...(message?.extras ?? []).map(e => `<font color="#7f0000">[${Markup.esc(e.label)}]</font>`)
                        ].filter(Boolean).join(" ")
                        width: list.width
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                        font { family: "RuneScape Plain 12"; pixelSize: 16 }
                        lineHeight: 14
                        lineHeightMode: Text.FixedHeight
                        color: message?.system ? "#000000" : "#0000ff"
                        opacity: message?.pending ? 0.6 : 1
                        text: message ? `<font color="#000000">${root.plain(message.author)}${message.system ? " " + Markup.esc(message.text ?? "") : ":"}</font> ${message.system ? "" : said}` : ""
                        onLinkActivated: link => root.card.openLink(link)
                        renderType: Text.CurveRendering
                    }
                }
            }
        }
        Words {
            anchors { left: list.left; bottom: list.bottom }
            visible: root.card.covered || root.card.messages.length === 0
            shadow: false
            color: "black"
            text: root.card.sharing ? "Hidden while you share your screen." : root.card.concealed ? "Public chat is hidden." : root.card.hasChannel ? "Nobody has said anything." : root.card.channel ? "Open a text channel in Discord." : "Attempting to join channel..."
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => list.by(event.angleDelta.y ? -event.angleDelta.y / 120 * 42 : -event.pixelDelta.y)
        }

        // === Scroll bar ===
        Item {
            x: 496
            y: 6
            width: 16
            height: box.paper - 28
            Rectangle { anchors.fill: parent; color: "#28231a" }
            Pic { name: "scrollup"; MouseArea { anchors.fill: parent; onClicked: list.by(-42) } }
            Pic { anchors.bottom: parent.bottom; name: "scrolldown"; MouseArea { anchors.fill: parent; onClicked: list.by(42) } }
            MouseArea {
                id: rail
                y: 16
                width: 16
                height: parent.height - 32
                readonly property int size: Math.round(Math.max(12, height * list.height / list.contentHeight))
                function to(y: real): void {
                    glide.stop();
                    list.contentY = Math.max(0, Math.min(1, (y - size / 2) / Math.max(1, height - size))) * list.end;
                    list.pinned = list.contentY >= list.end - 1;
                }
                onPressed: mouse => to(mouse.y)
                onPositionChanged: mouse => to(mouse.y)
                Item {
                    y: Math.round((rail.height - rail.size) * (list.end > 0 ? list.contentY / list.end : 0))
                    width: 16
                    height: rail.size
                    Pic { y: 5; height: parent.height - 10; name: "thumb"; fillMode: Image.TileVertically }
                    Pic { name: "thumbtop" }
                    Pic { anchors.bottom: parent.bottom; name: "thumbbottom" }
                }
            }
        }

        // === What you say ===
        Rectangle { x: 7; y: box.paper - 23; width: 505; height: 1; color: "#807660" }
        Item {
            id: line
            x: 10
            y: box.paper - 21
            width: 500
            height: 16
            visible: root.card.composer.open
            HoverHandler { id: over }
            Words { id: who; shadow: false; color: root.card.composer.error ? "#c00000" : "black"; text: root.card.composer.error || (root.card.composer.canSend ? "Say:" : "You can't talk here.") }
            TextInput {
                id: input
                anchors { left: who.right; leftMargin: 4; right: parent.right }
                height: 16
                visible: root.card.composer.canSend
                clip: true
                font: who.font
                color: "#0000ff"
                selectionColor: "#8a7a55"
                renderType: Text.CurveRendering
                activeFocusOnPress: true
                cursorDelegate: Text { text: "*"; font: input.font; color: "#0000ff"; renderType: Text.CurveRendering }
                // The card's own message box does the sending and keeps what is not sent yet.
                onTextEdited: { root.card.composer.error = ""; root.card.input.text = text; }
                Connections { target: root.card.input; function onTextChanged() { if (input.text !== root.card.input.text) input.text = root.card.input.text; } }
                Component.onCompleted: text = root.card.input.text
                Keys.onEscapePressed: { focus = false; root.card.composer.release(); }
                onAccepted: { root.card.composer.send(); list.by(1e6); }
                Text { visible: !input.activeFocus && !input.text; text: "*"; font: input.font; color: "#0000ff"; renderType: Text.CurveRendering }
            }
        }

        // === Buttons ===
        component Push: Pic {
            id: push
            property string text
            property string state_ // "" for none
            property bool on: true
            property bool chosen: false
            property bool wide: false
            signal clicked
            y: box.paper
            name: wide ? (over_.containsMouse ? "reporthover" : "report") : chosen ? "chatbuttonon" : over_.containsMouse ? "chatbuttonhover" : "chatbutton"
            Words { face: "Plain 11"; color: "white"; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; y: push.state_ ? -1 : 3; text: push.text }
            Words { face: "Plain 11"; color: push.on ? "#00ff00" : "#ff0000"; width: parent.width; horizontalAlignment: Text.AlignHCenter; y: 8; visible: push.state_ !== ""; text: push.state_ }
            MouseArea { id: over_; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: push.clicked() }
        }
        Push { x: 3; text: "All"; chosen: true; onClicked: list.by(1e6) }
        Push { x: 65; text: "Game"; on: Game.playing; state_: on ? "On" : "Off"; onClicked: Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "steam", "steam://open/games"]) }
        Push { x: 127; text: "Public"; on: !root.card.covered; state_: on ? "On" : "Hide"; onClicked: if (!root.card.sharing) root.card.conceal(!root.card.concealed) }
        Push { x: 189; text: "Private"; on: !SessionData.doNotDisturb; state_: on ? "On" : "Off"; onClicked: SessionData.setDoNotDisturb(!SessionData.doNotDisturb) }
        Push { x: 251; text: "Channel"; on: root.card.hasChannel; state_: root.card.hasChannel ? root.card.channel.name : "Off"; onClicked: root.card.openDiscord() }
        Push { x: 313; text: "Clan"; on: !(AudioService.source?.audio?.muted ?? true); state_: on ? "On" : "Off"; onClicked: if (AudioService.source?.audio) AudioService.source.audio.muted = !AudioService.source.audio.muted }
        Push { x: 375; text: "Trade"; state_: "On"; onClicked: root.dux("clipboard", "toggle", "") }
        Push { x: 437; text: "Report"; wide: true; onClicked: root.dux("niri", "screenshot", "") }
    }
}
