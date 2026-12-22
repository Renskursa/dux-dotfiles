import QtQuick
import qs.Common

// Text in the shell's font.
Text {
    color: Theme.surfaceText
    font.family: Theme.fontFamily ?? ""
    font.pixelSize: Theme.fontSizeMedium
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    antialiasing: true
}
