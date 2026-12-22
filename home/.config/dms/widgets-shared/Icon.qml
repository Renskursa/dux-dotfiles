import QtQuick
import qs.Common

// A Material symbol by name.
Text {
    property string name: ""
    property real size: 20
    property bool filled: false

    text: name
    textFormat: Text.PlainText
    font.family: "Material Symbols Rounded"
    font.pixelSize: size
    font.weight: Font.Normal
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "GRAD": 0, "opsz": 24, "wght": 500 })
    color: Theme.surfaceText
    width: size
    height: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    antialiasing: true
    // Distance fields leave holes in the filled symbols; only a turning one needs them.
    property bool turning: false
    renderType: turning ? Text.QtRendering : Text.NativeRendering
}
