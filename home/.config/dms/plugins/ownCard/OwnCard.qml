import QtQuick
import Quickshell
import qs.Common
import "../../widgets-shared"

// A widget of your own: ~/.config/dms/widgets/<code>.qml. There can be as many of these as you like.
CardBase {
    id: root

    property real defaultWidth: 320
    property real defaultHeight: 200
    minWidth: 60
    minHeight: 40

    readonly property string code: pluginData.code ?? ""

    Code {
        id: own
        anchors.fill: parent
        card: root
        path: root.code && !root.code.includes("/") ? `${Quickshell.env("HOME")}/.config/dms/widgets/${root.code}.qml` : ""
    }
    Label {
        anchors.fill: parent
        visible: !own.item
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        color: own.problem ? Theme.error : Theme.surfaceVariantText
        text: own.problem || "Write this widget with Super+F10, C"
    }
}
