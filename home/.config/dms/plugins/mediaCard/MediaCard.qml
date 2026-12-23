pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import qs.Modules.DDash.Media
import "../../widgets-shared"

// The dash's media player as a desktop card. Colours, art shape, seekbar and transport are Dux's own
// components, so theme, shape and motion settings carry over.
DesktopPluginComponent {
    id: root

    property real defaultWidth: 360
    property real defaultHeight: 176
    minWidth: 240
    minHeight: 72

    // Set by Dux on the lock screen, where the card must not reach for the bar or open anything.
    property var lockHost: null
    property var screen: null
    readonly property point at: lockScreen ? Qt.point(parent?.parent?.x ?? 0, parent?.parent?.y ?? 0) : Place.onScreen(root, panel)

    // Settings
    readonly property string background: pluginData.background ?? "art"
    readonly property real backgroundOpacity: (pluginData.backgroundOpacity ?? 15) / 100
    readonly property string artStyle: {
        const chosen = pluginData.artStyle ?? "dash";
        return chosen === "dash" ? (MediaOptions.stored.artStyle ?? MediaOptions.defaultArtStyle) : chosen;
    }
    readonly property bool showSeekbar: pluginData.showSeekbar ?? true
    readonly property bool showLyrics: pluginData.showLyrics ?? false
    readonly property bool hideWhenIdle: pluginData.hideWhenIdle ?? false

    // Layout follows the shape the card is resized to.
    readonly property string layoutMode: height < 120 ? "strip" : (height > width * 0.85 ? "tall" : "wide")
    readonly property real padding: layoutMode === "strip" ? Theme.spacingM : Theme.spacingL

    readonly property bool idle: !deck.presentation
    readonly property var presentation: deck.presentation
    readonly property string title: presentation?.title || I18n.tr("Unknown Track")
    readonly property string subtitle: [presentation?.artist || presentation?.identity, layoutMode === "tall" ? presentation?.album : ""].filter(Boolean).join(" · ")
    // Art colours are only readable on the card. Straight on the wallpaper, use primary like the clock.
    readonly property bool bare: background === "none"
    readonly property color titleColor: !bare && MediaAccentService.artAccent ? MediaAccentService.readableHighlight : Theme.primary
    readonly property alias player: deck
    readonly property bool scrolling: deck.live && !!presentation?.playing

    visible: !(idle && hideWhenIdle && !own.shown && !DesktopWidgetRegistry.editing)

    // === The bar's media item and clock step aside while their desktop widgets can be seen ===
    readonly property bool hideOnBar: pluginData.hideOnBar ?? true
    readonly property bool hideClockOnBar: pluginData.hideClockOnBar ?? true
    readonly property var panel: lockScreen ? null : QsWindow.window
    readonly property string screenName: panel?.screen?.name ?? screen?.name ?? ""
    readonly property bool editingBar: BarWidgetService.editingBarId !== "" && BarWidgetService.editingScreenName === screenName

    readonly property bool mediaInView: visible && !idle && !!panel && inView(at.x, at.y, width, height)
    readonly property var clockInstance: (SettingsData.desktopWidgetInstances ?? []).find(i => ["desktopClock", "clockCard"].includes(i.widgetType) && i.enabled !== false && DesktopWidgetRegistry.showsOnScreen(i.config?.displayPreferences, panel?.screen)) ?? null
    readonly property bool clockInView: !!clockInstance && inView(clockPlace.widgetX, clockPlace.widgetY, clockPlace.widgetWidth, clockPlace.widgetHeight)

    DesktopWidgetGeometry {
        id: clockPlace
        instanceId: root.clockInstance?.id ?? ""
        instanceData: root.clockInstance
        screen: root.panel?.screen ?? null
    }

    // niri does not say where tiled windows are, only how wide they are. Columns start at the left edge
    // and scroll once they no longer fit, so their total width tells whether they reach a widget.
    function inView(left: real, top: real, w: real, h: real): bool {
        if (!CompositorService.isNiri || !screenName)
            return false;
        const workspace = NiriService.allWorkspaces.find(ws => ws.output === screenName && ws.is_active);
        if (!workspace)
            return false;
        const enough = 0.25; // of the widget may be hidden
        const gap = SettingsData.niriLayoutGapsOverride >= 0 ? SettingsData.niriLayoutGapsOverride : 4;
        const columns = {};
        for (const win of NiriService.windows) {
            if (win.workspace_id !== workspace.id || !win.layout)
                continue;
            const [tileWidth, tileHeight] = win.layout.tile_size;
            if (!win.is_floating) {
                const column = win.layout.pos_in_scrolling_layout?.[0] ?? 1;
                columns[column] = Math.max(columns[column] ?? 0, tileWidth);
                continue;
            }
            const at = win.layout.tile_pos_in_workspace_view;
            if (!at)
                continue;
            const overlapX = Math.min(left + w, at[0] + tileWidth) - Math.max(left, at[0]);
            const overlapY = Math.min(top + h, at[1] + tileHeight) - Math.max(top, at[1]);
            if (overlapX > 0 && overlapY > 0 && overlapX * overlapY > enough * w * h)
                return false;
        }
        const reach = Object.values(columns).reduce((sum, width) => sum + width + gap, 0);
        return reach <= left + w * enough;
    }

    // The clock card can show the weather too, and then the bar's copy goes with the bar's clock.
    readonly property bool weatherOnClock: clockInstance?.widgetType === "clockCard" && (clockInstance.config?.showWeather ?? true) && SettingsData.weatherEnabled

    // Not on the lock screen: its card is another one, and the bar is not in sight there.
    readonly property bool hidesMedia: hideOnBar && mediaInView && !editingBar
    readonly property bool hidesClock: hideClockOnBar && !!panel && clockInView && !editingBar
    readonly property bool hidesWeather: hidesClock && weatherOnClock
    Component.onCompleted: BarItems.add(root)
    Component.onDestruction: BarItems.remove(root)

    // What Dux's media components expect of the dash's media tab.
    QtObject {
        id: deck

        readonly property MprisPlayer activePlayer: MprisController.activePlayer
        readonly property real stableLength: MprisController.activePlayerStableLength
        readonly property bool live: root.visible && (root.Window.window?.visible ?? false)
        readonly property color accent: MediaAccentService.accent
        readonly property bool isBrowser: /chrom/i.test(activePlayer?.identity ?? "")
        readonly property bool usePlayerVolume: !!activePlayer && activePlayer.volumeSupported && !isBrowser
        property bool isSeeking: false
        readonly property var presentation: mediaPresentation.current
    }

    MediaPresentation {
        id: mediaPresentation
        player: deck
    }

    // Spotify announces a new track with length 0 and corrects it without a change signal, so the shell
    // keeps the 0 and hides its seekbars. Ask the player again and hand the shared state the answer,
    // which brings back the dash's seekbar too. Gives up after a few tries: live streams have no length.
    readonly property string lengthKey: deck.activePlayer ? deck.activePlayer.dbusName + "|" + (deck.activePlayer.metadata?.["mpris:trackid"] ?? "") + "|" + MprisController.stableTitle : ""
    readonly property bool lengthMissing: deck.live && lengthKey !== "" && deck.stableLength <= 0
    property int lengthTries: 0

    onLengthKeyChanged: lengthTries = 0
    onLengthMissingChanged: lengthTries = 0

    Timer {
        interval: 700
        repeat: true
        running: root.lengthMissing && root.lengthTries < 6
        onTriggered: {
            if (lengthQuery.running)
                return;
            root.lengthTries++;
            lengthQuery.key = root.lengthKey;
            lengthQuery.command = ["busctl", "--user", "--json=short", "get-property", deck.activePlayer.dbusName, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Metadata"];
            lengthQuery.running = true;
        }
    }

    Process {
        id: lengthQuery
        property string key: ""

        stdout: StdioCollector {
            onStreamFinished: {
                if (lengthQuery.key !== root.lengthKey || deck.stableLength > 0)
                    return;
                try {
                    const seconds = Number(JSON.parse(text).data["mpris:length"]?.data ?? 0) / 1000000;
                    if (seconds > 1)
                        MprisController.activePlayerStableLength = seconds;
                } catch (e) {}
            }
        }
    }

    function openDash(): void {
        Quickshell.execDetached([Proc.dmsBin, "ipc", "call", "dash", "toggle", "media"]);
    }

    function formatTime(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds));
        const pad = value => String(value).padStart(2, "0");
        const hours = Math.floor(total / 3600);
        const minutes = Math.floor(total / 60) % 60;
        return hours > 0 ? `${hours}:${pad(minutes)}:${pad(total % 60)}` : `${minutes}:${pad(total % 60)}`;
    }

    Behind {
        anchors.fill: parent
        active: root.pluginData.behind ?? false
        lockScreen: root.lockScreen
        screenName: root.screenName
        at: root.at

        // === Card ===
        GlassCard {
            anchors.fill: parent
            mode: own.shown ? "none" : root.background
            tint: root.backgroundOpacity
            transparency: (root.pluginData.transparency ?? 0) / 100
            screenName: root.lockScreen ? "" : root.screenName
            backdrop: root.lockHost?.backgroundItem ?? null
            at: root.at
        }

        // Scrolling changes the player's volume, as on the bar.
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse
            enabled: deck.usePlayerVolume
            onWheel: event => {
                if (event.angleDelta.y === 0)
                    return;
                const step = SettingsData.audioWheelScrollAmount / 100 * Math.sign(event.angleDelta.y);
                deck.activePlayer.volume = Math.max(0, Math.min(1, deck.activePlayer.volume + step));
            }
        }

        Look { id: own; card: root }
        Loader {
            anchors.fill: parent
            anchors.margins: root.padding
            active: root.idle && !own.shown
            sourceComponent: root.layoutMode === "strip" ? idleStrip : idleCard
        }

        Component {
            id: idleCard
            MediaEmptyState {}
        }

        Component {
            id: idleStrip

            Item {
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "music_note"
                        size: Theme.iconSize
                        color: Theme.primary
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("No media found.", "Media player empty state when no player is running")
                        color: Theme.onSurfaceVariant
                        font.pixelSize: Theme.fontSizeMedium
                    }
                }
            }
        }

        Item {
            id: body
            anchors.fill: parent
            anchors.margins: root.padding
            visible: !root.idle && !own.shown

            readonly property bool tall: root.layoutMode === "tall"
            readonly property bool strip: root.layoutMode === "strip"
            readonly property real gap: strip ? Theme.spacingM : Theme.spacingL

            // === Artwork: opens the dash's media tab ===
            MediaArtSurface {
                id: art

                readonly property real side: body.tall ? Math.max(0, Math.min(body.width, body.height - controls.implicitHeight - Theme.spacingL)) : Math.min(body.height, body.width * 0.44)

                x: body.tall ? Math.round((body.width - width) / 2) : 0
                y: body.tall ? 0 : Math.round((body.height - height) / 2)
                width: Math.round(side)
                height: width
                artStyle: root.artStyle
                playing: !!root.presentation?.playing
                live: deck.live
                scale: artTap.pressed ? 0.95 : 1

                Behavior on scale {
                    enabled: !Theme.reduceMotion
                    NumberAnimation {
                        duration: Theme.expressiveDurations.expressiveFastSpatial
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
                    }
                }

                MediaArtwork {
                    anchors.fill: parent
                    cornerRadius: 0
                    keepLoaded: deck.live
                    artUrl: root.presentation?.artUrl ?? ""
                }
            }

            MouseArea {
                id: artTap
                anchors.fill: art
                enabled: !root.lockScreen
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openDash()
            }

            // === Title, seekbar and transport ===
            Column {
                id: controls

                x: body.tall ? 0 : art.width + body.gap
                y: body.tall ? body.height - height : Math.round((body.height - height) / 2)
                width: (body.strip ? stripTransport.x - Theme.spacingS : body.width) - x
                spacing: body.strip ? 0 : Theme.spacingS
                // On a card too low for all of it everything is a little smaller.
                scale: Math.min(1, body.height / Math.max(1, height))
                transformOrigin: body.tall ? Item.Bottom : Item.Left

                Column {
                    width: parent.width
                    spacing: body.tall ? Theme.spacingXS : 0

                    ScrollingText {
                        id: titleText
                        width: parent.width
                        text: root.title
                        color: root.titleColor
                        font.pixelSize: body.strip ? Theme.fontSizeLarge : (body.tall ? Theme.fontSizeXXLarge : Theme.fontSizeXLarge + Theme.spacingXS)
                        // Regular weight selects the variable font; the axes give the dash's condensed title.
                        font.weight: Font.Normal
                        font.variableAxes: DashMetrics.mediaTitleFontAxes
                        horizontalAlignment: body.tall ? Text.AlignHCenter : Text.AlignLeft
                        active: root.scrolling
                        loop: true
                        fadeEdges: true
                        pxPerMs: DashMetrics.mediaTextScrollSpeed / 1000
                    }

                    Item {
                        width: parent.width
                        height: Math.max(subtitleText.height, lyric.item?.implicitHeight ?? 0)
                        clip: true
                        Behavior on height {
                            enabled: !Theme.reduceMotion
                            NumberAnimation {
                                duration: Theme.expressiveDurations.expressiveFastSpatial
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                            }
                        }

                        ScrollingText {
                            id: subtitleText
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            visible: !(lyric.item?.showing ?? false)
                            text: root.subtitle || " "
                            color: Theme.surfaceText
                            font.pixelSize: body.strip ? Theme.fontSizeSmall : Theme.fontSizeMedium
                            horizontalAlignment: body.tall ? Text.AlignHCenter : Text.AlignLeft
                            active: root.scrolling
                            loop: true
                            fadeEdges: true
                            pxPerMs: DashMetrics.mediaTextScrollSpeed / 1000
                        }

                        LyricsSubscription {
                            active: root.showLyrics && LyricsService.allowed && deck.live && !root.idle
                        }

                        // The current lyric takes the artist's line while a synced one is up.
                        Loader {
                            id: lyric
                            anchors.fill: parent
                            active: root.showLyrics && LyricsService.allowed && LyricsService.controller.enabled && LyricsService.controller.synced
                            sourceComponent: LyricLines {
                                controller: LyricsService.controller
                                visible: showing
                                pixelSize: subtitleText.font.pixelSize
                                centred: body.tall
                                // The tall card makes its cover smaller instead.
                                roomy: body.tall || body.height >= titleText.height + 2 * lineHeight + (body.strip ? 0 : (seek.visible ? seek.height + controls.spacing : 0) + transport.height + controls.spacing)
                                live: deck.live
                                playing: root.scrolling
                            }
                        }
                    }
                }

                Column {
                    id: seek
                    width: parent.width
                    visible: !body.strip && root.showSeekbar && (root.presentation?.length ?? 0) > 0

                    MediaSeekbar {
                        id: seekbar
                        width: parent.width
                        player: deck
                        accentTrackColor: MediaAccentService.accentRail
                        waveLineWidth: DashMetrics.mediaSeekbarExpressiveLineWidth
                        waveAmplitude: DashMetrics.mediaSeekbarExpressiveAmplitude
                        wavelength: DashMetrics.mediaSeekbarExpressiveWavelength
                        showHandle: true
                        handleSize: Theme.spacingM
                        handleDragWidth: DashMetrics.mediaSeekbarHandleDragWidth
                        handleDragHeight: DashMetrics.mediaSeekbarHeight
                        handleGap: Theme.spacingXS
                    }

                    Item {
                        width: parent.width
                        height: elapsed.implicitHeight
                        visible: body.tall || body.height >= 176

                        MediaTimeLabel {
                            id: elapsed
                            anchors.left: parent.left
                            text: root.formatTime(seekbar.value * (root.presentation?.length ?? 0))
                            reserveText: duration.text
                        }

                        MediaTimeLabel {
                            id: duration
                            anchors.right: parent.right
                            text: root.formatTime(root.presentation?.length ?? 0)
                        }
                    }
                }

                MediaTransport {
                    id: transport
                    width: parent.width
                    visible: !body.strip
                    player: deck
                    presentation: root.presentation
                    buttonSize: body.tall ? Theme.buttonHeightM : Theme.buttonHeightS
                }
            }

            // The strip has the bar's controls at the end of the row.
            Row {
                id: stripTransport
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: body.strip
                spacing: Theme.spacingXS

                DashTransportButton {
                    anchors.verticalCenter: parent.verticalCenter
                    player: deck
                    mediaAction: "play"
                    size: "s"
                    variant: "tonal"
                    round: false
                    iconFilled: true
                    containerColor: MediaAccentService.accentContainer
                    contentColor: MediaAccentService.onAccentContainer
                }

                DashTransportButton {
                    anchors.verticalCenter: parent.verticalCenter
                    player: deck
                    mediaAction: "next"
                    size: "s"
                    iconFilled: true
                }
            }
        }
    }
}
