import QtQuick

// Text as it was printed; with capitals as they were cut in stone.
Text {
    property bool capitals: false
    font { family: capitals ? "Cinzel" : "IM FELL English"; pixelSize: 15; weight: capitals ? Font.DemiBold : Font.Normal }
    color: "#3a2413"
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    renderType: Text.QtRendering
}
