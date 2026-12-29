pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import "../plugins/ownCard/discordCard/Markup.js" as Markup
import "../widgets-shared"
import "../plugins/ownCard/discordCard/parts"

// Recent messages of the channel open in Vesktop. The DuxChannel Vencord plugin (~/dev/Vencord,
// src/userplugins) writes them to the runtime dir. Everything in that file is other people's text:
// Markup.js escapes it before anything is drawn, and images load from Discord's CDN alone.
// widget: discordCard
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
    readonly property bool acceptsKeyboardFocus: own.item?.wantsKeys ?? composer.wantsKeys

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
    readonly property alias input: composer.input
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
            id: glass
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
                    color: glass.accent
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
                        color: glass.accent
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
                anchors.centerIn: list
                width: list.width - Theme.spacingL * 2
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

            MessageList {
                id: list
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
                card: root
                glass: glass
                active: !own.shown
            }

            Composer {
                id: composer
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: Theme.spacingM
                }
                card: root
                glass: glass
            }
        }
    }
}
