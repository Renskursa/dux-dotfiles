import QtQuick
import qs.Common

// A card's heading, in the same narrow bold letters as Dux's song titles.
Item {
    id: root

    property string icon: ""
    property string text: ""
    property string note: ""
    property color color: Theme.primary

    implicitHeight: title.implicitHeight

    Icon {
        id: mark
        anchors.verticalCenter: parent.verticalCenter
        visible: root.icon !== ""
        name: root.icon
        size: Theme.iconSize - 4
        color: root.color
    }
    Label {
        id: title
        anchors.verticalCenter: parent.verticalCenter
        x: mark.visible ? mark.width + Theme.spacingS : 0
        width: Math.min(implicitWidth, root.width - x - (note.visible ? note.implicitWidth + Theme.spacingS : 0))
        text: root.text
        color: root.color
        elide: Text.ElideRight
        font.pixelSize: Theme.fontSizeXLarge
        font.weight: Font.Normal
        font.variableAxes: ({ "wght": 700, "wdth": 25, "ROND": 100, "GRAD": 100 })
    }
    Label {
        id: note
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        text: root.note
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
    }
}
