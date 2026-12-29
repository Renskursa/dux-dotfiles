import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Common
import "../../plugins/ownCard/discordCard/Markup.js" as Markup

// The channel as a letter. Its seal hides what is written, and shows it again.
// size: 310, 430
Item {
    id: root
    required property var card
    readonly property bool wantsKeys: card.composer.canSend && !card.composer.releasing && line.visible && (over.hovered || input.activeFocus)
    // Names in fancy letters, as plain ones: the font has no others.
    function plain(name: string): string { return Markup.esc((name ?? "").normalize("NFKC")); }

    Fonts {}
    Item {
        width: 310
        height: 430
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)

        Piece { name: "letter" }

        // === To whom ===
        Words {
            x: 26
            y: 18
            width: 258
            height: 26
            capitals: true
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
            font { pixelSize: 19; weight: Font.Bold }
            color: "#8e2415"
            text: root.card.hasChannel && !root.card.covered ? root.card.channel.name.normalize("NFKC") : "Discord"
        }
        Words {
            x: 26
            y: 42
            width: 258
            height: 18
            horizontalAlignment: Text.AlignHCenter
            font { pixelSize: 14; italic: true }
            color: "#6b4a2a"
            text: !root.card.hasChannel || root.card.covered ? "" : root.card.channel.older ? "Older messages" : root.card.channel.server ?? ""
        }
        Rectangle { x: 60; y: 63; width: 190; height: 1; color: "#8e2415"; opacity: 0.45 }

        // === What is said ===
        Flickable {
            id: list
            x: 26
            y: 70
            width: 258
            height: 296
            clip: true
            interactive: false
            // What has gone by fades away at the top, instead of being cut through a line.
            layer.enabled: contentY > 0
            layer.smooth: true
            layer.effect: MultiEffect { autoPaddingEnabled: false; maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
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
                spacing: 3
                visible: !root.card.covered
                Repeater {
                    model: ScriptModel { values: root.card.messages.map(m => m.id) }
                    Text {
                        required property string modelData
                        readonly property var entry: root.card.entries[modelData] ?? null
                        readonly property var message: entry?.message ?? null
                        readonly property var rows: Markup.rows(message?.body ?? [], { mono: "monospace", code: "#e0cb9b", mention: "#e6d2a0", accent: "#8e2415", onAccent: "#f8edd0", cover: "#8a6a3c", emoji: 16, bigEmoji: 32, revealed: false })
                        readonly property string said: [
                            message?.reply ? `<i><font color="#7d5d38">to ${root.plain(message.reply.author)}:</font></i>` : "",
                            rows.map(r => (r.bullet ? Markup.esc(r.bullet) + " " : "") + (r.kind === "code" ? Markup.esc(r.text) : r.html)).join("<br>"),
                            ...(message?.extras ?? []).map(e => `<i><font color="#23467c">${Markup.esc(e.label)}</font></i>`)
                        ].filter(Boolean).join(" ")
                        width: list.width
                        topPadding: entry?.first ? 5 : 0
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                        font { family: "IM FELL English"; pixelSize: 15 }
                        color: "#3a2413"
                        opacity: message?.pending ? 0.55 : 1
                        text: !message ? "" : message.system ? `<i>${root.plain(message.author)} ${Markup.esc(message.text ?? "")}</i>`
                            : (entry.first ? `<font color="#8e2415"><b>${root.plain(message.author)}</b></font>&nbsp; ` : "") + said
                        onLinkActivated: link => root.card.openLink(link)
                        renderType: Text.QtRendering
                    }
                }
            }
        }
        Rectangle {
            id: fade
            anchors.fill: list
            visible: false
            layer.enabled: true
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.12; color: "white" }
            }
        }
        Words {
            anchors.centerIn: list
            width: list.width - 20
            visible: root.card.covered || root.card.messages.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font { pixelSize: 17; italic: true }
            color: "#7d5d38"
            text: root.card.sharing ? "Sealed while you share your screen" : root.card.concealed ? "This letter is sealed" : !root.card.channel ? "Waiting for Vesktop" : root.card.channel.state === "private" ? "A private chat" : root.card.hasChannel ? "Nothing is written here yet" : "Open a text channel in Discord"
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => list.by(event.angleDelta.y ? -event.angleDelta.y / 120 * 54 : -event.pixelDelta.y)
        }

        // === What you write ===
        Item {
            id: line
            x: 26
            y: 378
            width: 204
            height: 26
            visible: root.card.composer.open
            HoverHandler { id: over }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: input.activeFocus ? "#8e2415" : "#8a6a3c"; opacity: 0.7 }
            Words {
                anchors.fill: parent
                visible: !input.text || root.card.composer.error !== ""
                font { pixelSize: 15; italic: true }
                color: root.card.composer.error ? "#b02a16" : "#8a6a3c"
                text: root.card.composer.error || (root.card.composer.canSend ? "Write…" : "You cannot write here")
            }
            TextInput {
                id: input
                anchors.fill: parent
                visible: root.card.composer.canSend
                opacity: root.card.composer.error ? 0 : 1
                clip: true
                verticalAlignment: TextInput.AlignVCenter
                font { family: "IM FELL English"; pixelSize: 15 }
                color: "#3a2413"
                selectionColor: "#c9a24a"
                renderType: Text.QtRendering
                activeFocusOnPress: true
                // The card's own message box does the sending and keeps what is not sent yet.
                onTextEdited: { root.card.composer.error = ""; root.card.input.text = text; }
                Connections { target: root.card.input; function onTextChanged() { if (input.text !== root.card.input.text) input.text = root.card.input.text; } }
                Component.onCompleted: text = root.card.input.text
                Keys.onEscapePressed: { focus = false; root.card.composer.release(); }
                onAccepted: { root.card.composer.send(); list.by(1e6); }
            }
        }

        // === The seal ===
        Piece {
            x: 234
            y: 354
            name: "seal"
            scale: seal.pressed ? 0.94 : seal.containsMouse ? 1.05 : 1
            Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 140; easing.type: Easing.OutCubic } }
            MouseArea { id: seal; anchors.fill: parent; anchors.margins: 8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!root.card.sharing) root.card.conceal(!root.card.concealed) }
        }
    }
}
