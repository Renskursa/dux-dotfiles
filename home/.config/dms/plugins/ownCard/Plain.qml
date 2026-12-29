import QtQuick
import qs.Common
import "../../widgets-shared"

// The card for a widget that is only what is drawn on it.
CardBase {
    id: root

    property real defaultWidth: 320
    property real defaultHeight: 200
    minWidth: 60
    minHeight: 40

    readonly property string widget: pluginData.widget ?? ""
    property string problem: "" // of a whole card

    Code {
        id: own
        anchors.fill: parent
        card: root
        path: root.widget && !root.widget.includes("/") && !root.problem ? Themes.widget(pluginData.look ?? "", root.widget) : ""
    }
    Label {
        anchors.fill: parent
        visible: !own.item && (text !== hint || !root.pluginData.look) // of a theme that may not run it
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        color: text === hint ? Theme.surfaceVariantText : Theme.error
        text: root.problem || own.problem || hint
        readonly property string hint: "Choose what this is in its settings, or write it with Super+F10, C"
    }
}
