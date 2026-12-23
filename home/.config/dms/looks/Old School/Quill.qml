import QtQuick

// The game's quill letters, large: `size` for one of their pixels.
Item {
    id: root
    property alias text: letters.text
    property alias color: letters.color
    property real size: 1
    width: letters.width
    height: letters.height
    Text { x: root.size; y: root.size; text: letters.text; font: letters.font; color: "#c0000000"; renderType: Text.CurveRendering; textFormat: Text.PlainText }
    Text { id: letters; font { family: "RuneScape Quill"; pixelSize: 32 * root.size } color: "#fff0d8"; renderType: Text.CurveRendering; textFormat: Text.PlainText }
}
