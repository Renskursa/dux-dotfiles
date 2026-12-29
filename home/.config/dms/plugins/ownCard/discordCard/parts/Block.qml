import QtQuick
import qs.Common
import qs.Widgets

// One line or code block of a message.
Item {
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
        onLinkActivated: link => block.row.follow(link)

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
