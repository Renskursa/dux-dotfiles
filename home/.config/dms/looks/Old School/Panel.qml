import QtQuick

// A card that is one of the game's windows: what is in it goes by that picture's pixels.
Item {
    id: root
    required property var card
    property alias back: window.name
    default property alias contents: window.data
    readonly property real dpr: card.panel?.devicePixelRatio ?? 1
    Fonts {}
    Pic {
        id: window
        transformOrigin: Item.TopLeft
        scale: Math.max(1, Math.floor(Math.min(root.width / implicitWidth, root.height / implicitHeight) * root.dpr + 0.02)) / root.dpr
    }
}
