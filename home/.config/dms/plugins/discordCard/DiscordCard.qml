pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import "Markup.js" as Markup
import "../../widgets-shared"

// Recent messages of the channel open in Vesktop. The DuxChannel Vencord plugin (~/dev/Vencord,
// src/userplugins) writes them to the runtime dir. Everything in that file is other people's text:
// Markup.js escapes it before anything is drawn, and images load from Discord's CDN alone.
// Messages typed here go back to the plugin over a socket in the same directory.
DesktopPluginComponent {
    id: root

    property real defaultWidth: 360
    property real defaultHeight: 320
    minWidth: 240
    minHeight: 140

    // Set by Dux.
    property var screen: null
    readonly property var panel: QsWindow.window
    readonly property string screenName: panel?.screen?.name ?? screen?.name ?? ""
    readonly property point at: Place.onScreen(root, panel)
    // Only the message box needs the keyboard. Passing over or clicking the rest leaves it with your window.
    readonly property bool acceptsKeyboardFocus: own.item?.wantsKeys ?? (composer.visible && composer.canSend && !composer.releasing && (composerHover.hovered || input.getActiveFocus()))

    // Settings
    readonly property real backgroundOpacity: (pluginData.backgroundOpacity ?? 40) / 100
    readonly property int maxLines: Number(pluginData.maxLines ?? 12)
    readonly property bool roleColors: pluginData.roleColors ?? false
    readonly property bool hideWhileSharing: pluginData.hideWhileSharing ?? true
    readonly property bool hideWhenIdle: pluginData.hideWhenIdle ?? false

    property var channel: null
    readonly property var messages: channel?.state === "channel" ? (channel.messages ?? []) : []
    readonly property bool hasChannel: channel?.state === "channel"
    readonly property string channelId: hasChannel ? channel.channelId : ""

    // Hidden by the eye button, or by itself during a screen share.
    property bool concealed: false
    function conceal(on: bool): void {
        concealed = on;
        setData("concealed", on);
    }
    // For a look of your own, which has to write and send too.
    readonly property alias composer: composer
    readonly property alias input: input
    readonly property bool sharing: hideWhileSharing && PrivacyService.screensharingActive
    readonly property bool covered: concealed || sharing

    // The list is keyed by message id, so edits update a bubble in place and only new ones animate in.
    readonly property var entries: {
        const map = {};
        for (let i = 0; i < messages.length; i++) {
            const joins = (a, b) => !!a && !!b && !a.system && !b.system && a.authorId === b.authorId && Math.abs(b.time - a.time) < 7 * 60000;
            map[messages[i].id] = {
                message: messages[i],
                first: !joins(messages[i - 1], messages[i]),
                last: !joins(messages[i], messages[i + 1])
            };
        }
        return map;
    }

    visible: !(hideWhenIdle && !hasChannel && !DesktopWidgetRegistry.editing)

    function openDiscord(): void {
        const open = CompositorService.isNiri ? NiriService.windows.find(w => w.app_id === "vesktop") : null;
        if (open)
            NiriService.focusWindow(open.id);
        else
            Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "vesktop"]); // a running one in the tray shows its window
    }

    function openLink(link: string): void {
        const url = Markup.safeUrl(link);
        if (url)
            Qt.openUrlExternally(url);
    }

    function avatarUrl(url: string): string {
        return /^https:\/\/(cdn|media)\.discordapp\.(com|net)\//.test(url) || /^https:\/\/([a-z]+\.)?discord\.com\/assets\//.test(url) ? url : "";
    }

    function parse(text: string): void {
        try {
            const data = JSON.parse(text);
            channel = data?.version === 1 ? data : null;
        } catch (e) {
            channel = null;
        }
    }

    onPluginServiceChanged: concealed = getData("concealed", false)
    Component.onCompleted: PrivacyService.refCount++
    Component.onDestruction: PrivacyService.refCount--

    FileView {
        id: feed
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/dux-discord/channel.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: root.channel = null
    }

    // Until Vesktop has written the file there may be no directory to watch either.
    Timer {
        interval: 3000
        repeat: true
        running: root.channel === null
        onTriggered: feed.reload()
    }

    Behind {
        anchors.fill: parent
        active: root.pluginData.behind ?? false
        screenName: root.screenName
        at: root.at

        // === Card ===
        GlassCard {
            id: card
            anchors.fill: parent
            mode: own.shown ? "none" : root.pluginData.background ?? "surface"
            tint: root.backgroundOpacity
            transparency: (root.pluginData.transparency ?? 0) / 100
            screenName: root.screenName
            at: root.at
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openDiscord()
        }

        Look { id: own; card: root }
        Item {
            anchors.fill: parent
            visible: !own.shown

            // === Header ===
            Item {
                id: header
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: Theme.spacingM
                    leftMargin: Theme.spacingL
                    rightMargin: Theme.spacingM
                }
                height: Math.max(titles.implicitHeight, eye.height)

                DIcon {
                    id: kindIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.covered || !root.hasChannel ? "forum" : ({ thread: "forum", voice: "volume_up", dm: "person" })[root.channel.kind] ?? "tag"
                    size: Theme.iconSize
                    color: card.accent
                }

                Column {
                    id: titles
                    anchors.left: kindIcon.right
                    anchors.leftMargin: Theme.spacingS
                    anchors.right: eye.left
                    anchors.rightMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        width: parent.width
                        text: root.hasChannel && !root.covered ? root.channel.name : "Discord"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: card.accent
                        font.pixelSize: Theme.fontSizeXLarge
                        font.weight: Font.Normal
                        font.variableAxes: DashMetrics.mediaTitleFontAxes
                    }

                    StyledText {
                        width: parent.width
                        visible: text !== ""
                        text: !root.hasChannel || root.covered ? "" : (root.channel.older ? "Viewing older messages" : root.channel.server)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }

                DActionButton {
                    id: eye
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: root.covered ? "visibility_off" : "visibility"
                    enabled: !root.sharing
                    tooltipText: root.concealed ? "Show messages" : "Hide messages"
                    onClicked: root.conceal(!root.concealed)
                }
            }

            // === Nothing to show ===
            Column {
                anchors.centerIn: listArea
                width: listArea.width - Theme.spacingL * 2
                spacing: Theme.spacingS
                visible: root.covered || root.messages.length === 0

                DIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: root.covered ? "visibility_off" : (root.channel?.state === "private" ? "lock" : "forum")
                    size: Theme.iconSize * 1.5
                    color: Theme.onSurfaceVariant
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: Theme.onSurfaceVariant
                    font.pixelSize: Theme.fontSizeMedium
                    text: {
                        if (root.sharing)
                            return "Hidden while you share your screen";
                        if (root.concealed)
                            return "Messages hidden";
                        if (!root.channel)
                            return "Waiting for Vesktop";
                        if (root.channel.state === "private")
                            return "Private chat hidden";
                        return root.hasChannel ? "No messages here yet" : "Open a text channel in Discord";
                    }
                }
            }

            // === Messages, newest at the bottom ===
            Item {
                id: listArea
                anchors {
                    top: header.bottom
                    left: parent.left
                    right: parent.right
                    bottom: composer.visible ? composer.top : parent.bottom
                    topMargin: Theme.spacingS
                    leftMargin: Theme.spacingM
                    rightMargin: Theme.spacingM
                    bottomMargin: composer.visible ? Theme.spacingS : Theme.spacingM
                }

                // A plain column, not a ListView: there are 40 messages at most, and with every height known the
                // scroll range is exact.
                Item {
                    id: topFade
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: Math.min(1, Theme.spacingXL / Math.max(1, list.height)); color: "white" }
                        }
                    }
                }

                Flickable {
                    id: list

                    readonly property real step: 100
                    readonly property real bottomY: Math.max(0, contentHeight - height)
                    property real goal: 0
                    // Follows new messages until someone scrolls up.
                    property bool pinned: true

                    anchors.fill: parent
                    visible: !root.covered
                    clip: true
                    // Older messages fade out under the header. A mask, as the glass has no one colour to fade to.
                    layer.enabled: contentY > 0.5
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: topFade
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: Math.max(height, messageColumn.implicitHeight)

                    function clamp(y: real): real {
                        return Math.max(0, Math.min(bottomY, y));
                    }

                    function toBottom(): void {
                        glide.stop();
                        pinned = true;
                        contentY = bottomY;
                    }

                    // Quick notches add up instead of restarting from wherever the glide has got to.
                    function scrollBy(distance: real): void {
                        cancelFlick();
                        goal = clamp((glide.running ? goal : contentY) + distance);
                        pinned = goal >= bottomY - 1;
                        if (Theme.reduceMotion) {
                            contentY = goal;
                            return;
                        }
                        glide.start();
                    }

                    onBottomYChanged: {
                        if (pinned)
                            toBottom();
                        else if (contentY > bottomY)
                            contentY = bottomY;
                    }
                    onDragStarted: {
                        glide.stop();
                        pinned = false;
                    }
                    onMovementEnded: pinned = contentY >= bottomY - 1

                    Connections {
                        target: root
                        function onChannelIdChanged() {
                            list.toBottom();
                        }
                    }

                    // A critically damped spring towards the goal. It keeps its speed when the goal moves, so a run
                    // of notches is one continuous motion.
                    FrameAnimation {
                        id: glide

                        // 95% of the way there within Dux's effects duration (200 ms), so it follows the
                        // animation speed setting too.
                        readonly property real stiffness: 4740 / Math.max(50, Theme.expressiveDurations.expressiveEffects)
                        property real velocity: 0

                        onRunningChanged: {
                            if (!running)
                                velocity = 0;
                        }
                        onTriggered: {
                            const dt = Math.min(frameTime, 0.05);
                            const offset = list.contentY - list.goal;
                            const push = (velocity + stiffness * offset) * dt;
                            const decay = Math.exp(-stiffness * dt);
                            velocity = (velocity - stiffness * push) * decay;
                            const next = list.goal + (offset + push) * decay;
                            if (Math.abs(next - list.goal) < 0.3 && Math.abs(velocity) < 5) {
                                list.contentY = list.goal;
                                stop();
                                return;
                            }
                            list.contentY = list.clamp(next);
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        // Everything takes the spring. Wheels can carry a pixelDelta and a touchpad device type too
                        // (Qt 6.12 on Wayland), so neither tells a touchpad apart.
                        onWheel: event => {
                            if (event.angleDelta.y !== 0)
                                list.scrollBy(-event.angleDelta.y / 120 * list.step);
                            else
                                list.scrollBy(-event.pixelDelta.y * 2);
                            event.accepted = true;
                        }
                    }

                    ScrollBar.vertical: DScrollbar {
                        targetFlickable: list
                    }

                    Column {
                        id: messageColumn
                        // Few messages sit at the bottom, next to the message box.
                        y: Math.max(0, list.height - implicitHeight)
                        width: list.width

                        Repeater {
                            model: ScriptModel {
                                values: own.shown ? [] : root.messages.map(m => m.id)
                            }
                            delegate: MessageRow {}
                        }
                    }
                }
            }

            // === Message box ===
            Item {
                id: composer

                readonly property string channelId: root.channelId
                readonly property bool canSend: root.channel?.canSend ?? false
                property string shownChannel: ""
                // Unsent text stays with its channel.
                property var drafts: ({})
                property string error: ""
                property bool releasing: false
                property int ref: 0
                property var sent: null

                readonly property bool open: root.hasChannel && !root.covered
                visible: open
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: Theme.spacingM
                }
                height: field.height + (errorText.visible ? errorText.height + Theme.spacingXS : 0)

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
                    id: composerHover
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
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: sendButton.left
                    anchors.rightMargin: Theme.spacingS
                    height: Math.max(field.minHeight, Math.min(contentHeight, Theme.fontSizeMedium * 1.4 * 5) + topPadding + bottomPadding)
                    enabled: composer.canSend
                    opacity: enabled ? 1 : 0.6
                    topPadding: Math.max(0, (field.minHeight - Theme.fontSizeMedium * 1.4) / 2)
                    bottomPadding: topPadding
                    horizontalPadding: Theme.spacingL
                    cornerRadius: field.minHeight / 2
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

                QtObject {
                    id: field
                    readonly property real minHeight: Theme.buttonHeightS
                    readonly property real height: input.height
                }

                DIconButton {
                    id: sendButton
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: height
                    variant: "filled"
                    containerColor: card.accentContainer
                    contentColor: card.accentText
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
        }
    }

    component MessageRow: Item {
        id: row

        required property string modelData
        // Keeps the last content while a removed row leaves.
        property var entry: root.entries[modelData] ?? null
        readonly property var message: entry?.message ?? null
        readonly property bool first: entry?.first ?? true
        readonly property bool last: entry?.last ?? true
        readonly property bool system: message?.system ?? false
        readonly property color ink: message?.own && !system ? card.accentText : Theme.surfaceText

        readonly property color fill: message?.own ? card.accentContainer : Theme.surfaceContainerHigh
        readonly property color accent: message?.own ? card.accentText : card.accent
        property bool revealed: false
        property bool expanded: false
        readonly property var rows: Markup.rows(message?.body ?? [], {
            mono: Theme.monoFontFamily,
            code: String(Theme.blend(fill, ink, 0.14)),
            mention: String(Theme.blend(fill, accent, 0.2)),
            accent: String(accent),
            onAccent: String(fill),
            cover: String(Theme.blend(fill, ink, 0.35)),
            emoji: Math.round(Theme.fontSizeMedium * 1.5),
            bigEmoji: Math.round(Theme.fontSizeMedium * 3),
            revealed: revealed
        })

        opacity: !shown ? 0 : (message?.pending ? 0.6 : 1)
        property bool shown: false
        Component.onCompleted: shown = true

        Behavior on opacity {
            enabled: !Theme.reduceMotion
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
            }
        }

        width: list.width
        height: bubble.height + (first ? Theme.spacingS : Theme.groupedListGap)

        DCircularImage {
            anchors.left: parent.left
            anchors.top: bubble.top
            width: Theme.avatarSize
            height: width
            visible: row.first && !row.system
            imageSource: row.first && row.message ? root.avatarUrl(row.message.avatar) : ""
            fallbackIcon: "person"
        }

        Rectangle {
            id: bubble

            readonly property real maxWidth: row.width - x

            x: Theme.avatarSize + Theme.spacingS
            anchors.bottom: parent.bottom
            width: Math.min(maxWidth, Math.max(content.widest, nameLine.visible ? nameLine.implicitWidth : 0) + Theme.spacingM * 2)
            height: content.height + Theme.spacingS * 2
            color: row.system ? "transparent" : row.message?.own ? Theme.withAlpha(row.fill, 0.85) : Theme.withAlpha(Theme.surfaceText, 0.1)
            radius: Theme.groupedListInnerRadius
            topLeftRadius: row.first ? Theme.cornerRadiusL : radius
            topRightRadius: topLeftRadius
            bottomLeftRadius: row.last ? Theme.cornerRadiusL : radius
            bottomRightRadius: bottomLeftRadius

            // Links, spoilers and "Show more" sit above this and take their own clicks.
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openDiscord()
            }

            Column {
                id: content
                x: Theme.spacingM
                y: Theme.spacingS
                width: bubble.maxWidth - Theme.spacingM * 2
                spacing: Theme.spacingXXS
                // The widest line decides the bubble's width.
                readonly property real widest: Math.max(body.visible ? body.widest : 0, notice.visible ? Math.min(Math.ceil(noticeSize.advanceWidth) + 1, width) : 0, replyLine.visible ? Math.min(replyLine.implicitWidth, width) : 0, extras.implicitWidth)

                StyledText {
                    id: replyLine
                    width: parent.width
                    visible: !!row.message?.reply
                    text: row.message?.reply ? "↱ " + [row.message.reply.author, row.message.reply.text].filter(Boolean).join(": ") : ""
                    wrapMode: Text.NoWrap
                    maximumLineCount: 1
                    color: Theme.withAlpha(row.ink, 0.6)
                    font.pixelSize: Theme.fontSizeSmall
                }

                Row {
                    id: nameLine
                    visible: row.first && !row.system
                    spacing: Theme.spacingS

                    StyledText {
                        id: author
                        width: Math.min(implicitWidth, content.width - time.implicitWidth - Theme.spacingS)
                        text: row.message?.author ?? ""
                        textFormat: Text.PlainText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        color: root.roleColors && row.message?.color ? row.message.color : (row.message?.own ? row.ink : card.accent)
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                    }

                    StyledText {
                        id: time
                        anchors.baseline: author.baseline
                        text: row.message ? new Date(row.message.time).toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : ""
                        color: Theme.withAlpha(row.ink, 0.6)
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }

                // Measured apart: what wrapped text says of its width depends on the width it has.
                TextMetrics { id: noticeSize; font: notice.font; text: notice.text }
                StyledText {
                    id: notice
                    width: parent.width
                    visible: row.system
                    text: `${row.message?.author ?? ""} ${row.message?.text ?? ""}`
                    color: Theme.onSurfaceVariant
                    font.pixelSize: Theme.fontSizeMedium
                }

                // Formatted text, cut off at the chosen number of lines.
                Item {
                    id: body

                    readonly property real wanted: blocks.implicitHeight
                    readonly property real limit: root.maxLines > 0 ? root.maxLines * Theme.fontSizeMedium * 1.4 : Infinity
                    readonly property bool cut: !row.expanded && wanted > limit + Theme.fontSizeMedium
                    readonly property real widest: {
                        let w = 0;
                        for (let i = 0; i < blockRepeater.count; i++)
                            w = Math.max(w, blockRepeater.itemAt(i)?.wantedWidth ?? 0);
                        return Math.min(w, content.width);
                    }

                    width: parent.width
                    height: cut ? limit : wanted
                    visible: !row.system && blockRepeater.count > 0
                    clip: cut

                    Column {
                        id: blocks
                        width: parent.width

                        Repeater {
                            id: blockRepeater
                            model: row.rows
                            delegate: Block {
                                row: row
                                boxWidth: bubble.width - Theme.spacingM * 2
                            }
                        }
                    }
                }

                StyledText {
                    id: more
                    visible: body.visible && (body.cut || row.expanded)
                    text: row.expanded ? "Show less" : "Show more"
                    color: row.accent
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: row.expanded = !row.expanded
                    }
                }

                StyledText {
                    visible: row.message?.failed ?? false
                    text: "Not sent"
                    color: Theme.error
                    font.pixelSize: Theme.fontSizeSmall
                }

                Column {
                    id: extras

                    Repeater {
                        model: row.message?.extras ?? []

                        Row {
                            id: extra
                            required property var modelData
                            spacing: Theme.spacingXS

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: extra.modelData.icon
                                size: Theme.fontSizeLarge
                                color: Theme.withAlpha(row.ink, 0.7)
                            }

                            StyledText {
                                width: Math.min(implicitWidth, content.width - Theme.fontSizeLarge - Theme.spacingXS)
                                text: extra.modelData.label
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.withAlpha(row.ink, 0.7)
                                font.pixelSize: Theme.fontSizeMedium
                            }
                        }
                    }
                }
            }
        }
    }

    // One line or code block of a message.
    component Block: Item {
        id: block

        required property var modelData
        required property int index
        required property var row
        required property real boxWidth
        // A row on its way out is gone before its blocks are.
        readonly property color ink: row?.ink ?? Theme.surfaceText
        readonly property color fill: row?.fill ?? Theme.surfaceContainerHigh
        readonly property bool code: modelData.kind === "code"
        readonly property real inset: (modelData.quote ? Theme.spacingM : 0) + modelData.indent * Theme.spacingL
        readonly property real gap: index > 0 && (code || modelData.style.startsWith("h")) ? Theme.spacingXS : 0
        readonly property real wantedWidth: inset + (code ? codeText.implicitWidth + Theme.spacingS * 2 : label.implicitWidth) + 1

        width: parent?.width ?? 0
        implicitHeight: gap + (code ? codeBox.height : label.implicitHeight)
        height: implicitHeight

        Rectangle {
            visible: block.modelData.quote
            width: 3
            height: parent.height
            radius: 1.5
            color: Theme.withAlpha(block.ink, 0.35)
        }

        StyledText {
            visible: block.modelData.bullet !== ""
            anchors.right: label.left
            anchors.rightMargin: Theme.spacingXS
            y: label.y
            text: block.modelData.bullet
            color: label.color
            font.pixelSize: label.font.pixelSize
        }

        StyledText {
            id: label
            visible: !block.code
            x: block.inset
            y: block.gap
            width: parent.width - x
            text: block.code ? "" : block.modelData.html
            textFormat: Text.RichText
            wrapMode: Text.Wrap
            verticalAlignment: Text.AlignTop
            color: block.modelData.style === "sub" ? Theme.withAlpha(block.ink, 0.6) : block.ink
            font.weight: block.modelData.style.startsWith("h") ? Theme.fontWeightBold : Theme.fontWeight
            font.pixelSize: ({
                    h1: Theme.fontSizeXLarge,
                    h2: Theme.fontSizeLarge + 1,
                    h3: Theme.fontSizeLarge,
                    sub: Theme.fontSizeSmall,
                    jumbo: Math.round(Theme.fontSizeMedium * 2.6)
                })[block.modelData.style] ?? Theme.fontSizeMedium
            onLinkActivated: link => {
                if (link === "spoiler:")
                    block.row.revealed = true;
                else
                    root.openLink(link);
            }

            HoverHandler {
                enabled: label.hoveredLink !== ""
                cursorShape: Qt.PointingHandCursor
            }
        }

        Rectangle {
            id: codeBox
            visible: block.code
            x: block.inset
            y: block.gap
            width: block.boxWidth - x
            height: codeText.implicitHeight + Theme.spacingS * 2
            radius: Theme.cornerRadiusS
            color: Theme.blend(block.fill, block.ink, 0.1)

            StyledText {
                id: codeText
                x: Theme.spacingS
                y: Theme.spacingS
                width: parent.width - Theme.spacingS * 2
                text: block.code ? block.modelData.text : ""
                isMonospace: true
                wrapMode: Text.WrapAnywhere
                color: block.ink
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
