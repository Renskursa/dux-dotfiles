import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

// The message box. What is typed goes to the plugin in Vesktop over a socket, which answers whether it was sent.
Item {
    id: composer

    required property var card
    required property var glass
    readonly property alias input: input
    readonly property bool wantsKeys: visible && canSend && !releasing && (hover.hovered || input.getActiveFocus())

    readonly property string channelId: card.channelId
    readonly property bool canSend: card.channel?.canSend ?? false
    property string shownChannel: ""
    // Unsent text stays with its channel.
    property var drafts: ({})
    property string error: ""
    property bool releasing: false
    property int ref: 0
    property var sent: null

    readonly property bool open: card.hasChannel && !card.covered
    visible: open
    height: input.height + (errorText.visible ? errorText.height + Theme.spacingXS : 0)

    onChannelIdChanged: {
        if (!channelId || channelId === shownChannel)
            return;
        if (shownChannel)
            drafts[shownChannel] = input.text;
        shownChannel = channelId;
        input.text = drafts[channelId] ?? "";
        error = "";
    }

    function send(): void {
        const content = input.text.trim();
        if (!content || !canSend || sent)
            return;
        if (content.length > 4000) {
            error = "Too long for one message";
            return;
        }
        error = "";
        sent = { ref: ++ref, channelId: shownChannel, content: input.text };
        input.text = "";
        answerTimeout.restart();
        if (socket.connected)
            socket.submit();
        else
            socket.connected = true;
    }

    // The text comes back unless something new was typed meanwhile.
    function fail(reason: string): void {
        if (!sent)
            return;
        answerTimeout.stop();
        const lost = sent;
        sent = null;
        if (lost.channelId !== shownChannel)
            drafts[lost.channelId] = lost.content;
        else if (input.text === "")
            input.text = lost.content;
        error = reason; // last: changing the text clears it
    }

    // Gives the keyboard back to the window that had it.
    function release(): void {
        input.setFocus(false);
        releasing = true;
        releaseTimer.restart();
    }

    HoverHandler {
        id: hover
    }

    Timer {
        id: releaseTimer
        interval: 200
        onTriggered: composer.releasing = false
    }

    Timer {
        id: answerTimeout
        interval: 17000
        onTriggered: composer.fail("No answer from Discord. Check the channel before sending again")
    }

    Socket {
        id: socket

        path: Quickshell.env("XDG_RUNTIME_DIR") + "/dux-discord/send.sock"

        function submit(): void {
            write(JSON.stringify(composer.sent) + "\n");
            flush();
        }

        onConnectedChanged: {
            if (connected && composer.sent)
                submit();
            else if (!connected && composer.sent)
                composer.fail("Vesktop closed the connection");
        }
        onError: {
            connected = false;
            composer.fail("Can't reach Vesktop");
        }

        parser: SplitParser {
            onRead: line => {
                let answer = null;
                try {
                    answer = JSON.parse(line);
                } catch (e) {}
                if (!answer || !composer.sent || answer.ref !== composer.sent.ref)
                    return;
                if (!answer.ok) {
                    composer.fail(answer.error || "Discord refused the message");
                    return;
                }
                answerTimeout.stop();
                composer.sent = null;
            }
        }
    }

    Item {
        id: keys

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                composer.release();
                event.accepted = true;
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                composer.send();
                event.accepted = true;
            }
        }
    }

    StyledText {
        id: errorText
        anchors.top: parent.top
        x: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        visible: composer.error !== ""
        text: composer.error
        wrapMode: Text.WordWrap
        color: Theme.error
        font.pixelSize: Theme.fontSizeSmall
    }

    DTextEdit {
        id: input
        readonly property real least: Theme.buttonHeightS
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: sendButton.left
        anchors.rightMargin: Theme.spacingS
        height: Math.max(least, Math.min(contentHeight, Theme.fontSizeMedium * 1.4 * 5) + topPadding + bottomPadding)
        enabled: composer.canSend
        opacity: enabled ? 1 : 0.6
        topPadding: Math.max(0, (least - Theme.fontSizeMedium * 1.4) / 2)
        bottomPadding: topPadding
        horizontalPadding: Theme.spacingL
        cornerRadius: least / 2
        backgroundColor: Theme.withAlpha(Theme.surfaceText, 0.1)
        normalBorderColor: "transparent"
        hidePlaceholderOnFocus: false
        placeholderText: composer.canSend ? "Message" : "You can't write here"
        keyForwardTargets: [keys]
        onTextEdited: {
            if (text !== "")
                composer.error = "";
        }
    }

    DIconButton {
        id: sendButton
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: height
        variant: "filled"
        containerColor: composer.glass.accentContainer
        contentColor: composer.glass.accentText
        iconName: "send"
        iconFilled: true
        iconSize: Theme.iconSizeSmall
        enabled: composer.canSend && !composer.sent && input.text.trim() !== ""
        tooltipText: "Send"
        tooltipSide: "top"
        onClicked: {
            composer.send();
            input.forceActiveFocus();
        }
    }
}
