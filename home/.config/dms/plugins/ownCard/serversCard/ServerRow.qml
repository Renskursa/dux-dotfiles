import QtQuick
import qs.Common
import "../../../widgets-shared"

// One server: its symbol, whether it is up, and who is on.
Rectangle {
    id: row

    required property var card
    required property var server
    readonly property bool up: server.up === true
    readonly property bool busy: server.online > 0
    readonly property string status: card.status(server, area.containsMouse)
    readonly property bool roomy: height >= 42 && status !== "" // for a second line

    radius: Theme.cornerRadiusM
    color: area.containsMouse && card.clicks ? Theme.surfaceHover : "transparent"

    Rectangle {
        id: badge
        width: Math.min(34, row.height - 2)
        height: width
        radius: width / 2
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        color: row.busy ? row.card.glass.accent : Theme.withAlpha(row.card.glass.accent, row.up ? 0.18 : 0.08)
        Icon {
            anchors.centerIn: parent
            name: row.server.icon
            size: Math.round(badge.width * 0.59)
            color: row.busy ? row.card.glass.readableOn(row.card.glass.accent) : Theme.withAlpha(row.card.glass.accent, row.up ? 1 : 0.5)
        }
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom }
            width: Math.round(badge.width * 0.3)
            height: width
            radius: width / 2
            color: row.up ? Theme.success : row.server.up === false ? Theme.error : Theme.surfaceTextMedium
        }
    }
    Label {
        id: name
        anchors { left: badge.right; leftMargin: Theme.spacingS; right: parent.right; top: parent.top; topMargin: row.roomy ? (row.height - 36) / 2 : (row.height - height) / 2 }
        text: row.server.name
        font.weight: Font.Medium
        elide: Text.ElideRight
    }
    Label {
        anchors { left: name.left; right: parent.right; rightMargin: 4; top: name.bottom }
        visible: row.roomy
        text: row.status
        color: row.busy ? row.card.glass.accent : Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
        elide: Text.ElideRight
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: row.card.clicks ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: row.card.press(row.server)
    }
}
