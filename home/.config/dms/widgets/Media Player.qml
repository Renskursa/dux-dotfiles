pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash
import qs.Modules.DDash.Media
import "../widgets-shared"
import "../widgets-shared/tools"
import "../plugins/ownCard/mediaCard"
import "../plugins/ownCard/mediaCard/parts"

// The dash's media player as a desktop card. Colours, art shape, seekbar and transport are Dux's own
// components, so theme, shape and motion settings carry over.
// widget: mediaCard
DesktopPluginComponent {
    id: root

    property real defaultWidth: 360
    property real defaultHeight: 176
    minWidth: 240
    minHeight: 72

    // Set by Dux on the lock screen, where the card must not reach for the bar or open anything.
    property var lockHost: null
    property var screen: null
    property point lockedAt
    readonly property point at: lockScreen ? lockedAt : Place.onScreen(root, panel)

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

    readonly property var panel: lockScreen ? null : QsWindow.window
    readonly property string screenName: panel?.screen?.name ?? screen?.name ?? ""

    OnBar { card: root }
    SongLength { player: deck }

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

                Glide on scale {}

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
                        Glide on height { curve: Theme.expressiveCurves.expressiveEffects }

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
