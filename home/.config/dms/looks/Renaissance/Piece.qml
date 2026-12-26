import QtQuick

// One of the pieces that carve.py made, which have two pixels for each unit.
Image {
    property string name
    source: name ? Qt.resolvedUrl("pieces/" + name + ".png") : ""
    width: implicitWidth / 2
    height: implicitHeight / 2
    asynchronous: true
    smooth: true
    mipmap: true
}
