pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "../Markup.js" as Markup

// One message: who, when, what they answer, their words and what comes with them.
Item {
    id: row

    required property var card // the whole card
    required property var glass
    required property string modelData
    // Keeps the last content while a removed row leaves.
    property var entry: card.entries[modelData] ?? null
    readonly property var message: entry?.message ?? null
    readonly property bool first: entry?.first ?? true
    readonly property bool last: entry?.last ?? true
    readonly property bool system: message?.system ?? false
    readonly property color ink: message?.own && !system ? glass.accentText : Theme.surfaceText

    readonly property color fill: message?.own ? glass.accentContainer : Theme.surfaceContainerHigh
    readonly property color accent: message?.own ? glass.accentText : glass.accent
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

    function follow(link: string): void {
        if (link === "spoiler:")
            revealed = true;
        else
            card.openLink(link);
    }

    opacity: !shown ? 0 : (message?.pending ? 0.6 : 1)
    property bool shown: false
    Component.onCompleted: shown = true

    Behavior on opacity {
        enabled: !Theme.reduceMotion
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
        }
    }

    height: bubble.height + (first ? Theme.spacingS : Theme.groupedListGap)

    DCircularImage {
        anchors.left: parent.left
        anchors.top: bubble.top
        width: Theme.avatarSize
        height: width
        visible: row.first && !row.system
        imageSource: row.first && row.message ? row.card.avatarUrl(row.message.avatar) : ""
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
            onClicked: row.card.openDiscord()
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
                    color: row.card.roleColors && row.message?.color ? row.message.color : (row.message?.own ? row.ink : row.glass.accent)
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
                readonly property real limit: row.card.maxLines > 0 ? row.card.maxLines * Theme.fontSizeMedium * 1.4 : Infinity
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
