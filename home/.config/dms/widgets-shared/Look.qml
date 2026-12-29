import QtQuick

// A look of your own for a card: ~/.config/dms/looks/<look>/<the card's id>.qml, named by the card's setting "look", or
// look/<the card's id>.qml in the theme of that name. It gets the card and draws all of it; without such a file the card is as usual.
Code {
    readonly property string look: card?.pluginData.look ?? ""
    readonly property bool shown: item !== null

    anchors.fill: parent
    path: look ? Themes.look(look, card.pluginId) : ""
}
