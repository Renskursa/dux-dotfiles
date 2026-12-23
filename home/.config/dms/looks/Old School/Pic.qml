import QtQuick

// One of the game's pictures, pixel for pixel.
Image {
    property string name
    source: name ? Qt.resolvedUrl("sprites/" + name + ".png") : ""
    smooth: false
}
