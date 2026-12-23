import QtQuick

// The game's letters; where these lie one pixel is one of its pixels.
Text {
    id: words
    property bool shadow: true
    property string face: "Plain 12" // or Plain 11, Bold 12, Quill 8
    font { family: "RuneScape " + face; pixelSize: 16 }
    color: "#ff981f"
    textFormat: Text.PlainText
    renderType: Text.CurveRendering
    Loader {
        z: -1
        active: words.shadow
        sourceComponent: Text { x: 1; y: 1; width: words.width; text: words.text; font: words.font; color: "black"; elide: words.elide; wrapMode: words.wrapMode; maximumLineCount: words.maximumLineCount; horizontalAlignment: words.horizontalAlignment; renderType: words.renderType; textFormat: Text.PlainText }
    }
}
