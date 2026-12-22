import QtQuick
import Quickshell

// A look of your own for a card: ~/.config/dms/looks/<look>/<the card's id>.qml, named by the card's setting "look". It gets
// the card and draws all of it; without such a file the card is as usual.
Loader {
    id: root

    required property var card
    readonly property string look: card.pluginData.look ?? ""
    readonly property bool shown: status === Loader.Ready

    anchors.fill: parent
    onLookChanged: load()
    Component.onCompleted: load()
    function load(): void {
        if (look)
            setSource("file://" + [Quickshell.env("HOME"), ".config/dms/looks", encodeURIComponent(look), card.pluginId + ".qml"].join("/"), { card: card });
        else
            source = "";
    }
}
