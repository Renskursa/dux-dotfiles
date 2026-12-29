import QtQuick

// Far-off lightning: the wall lights up softly, now and then. Never more than two pulses, and seconds between them.
Item {
    id: root
    property var scene: null

    Rectangle {
        anchors.fill: parent
        opacity: (root.scene?.flash ?? 0) * 0.34
        gradient: Gradient {
            GradientStop { position: 0; color: "#e4e9ff" }
            GradientStop { position: 1; color: "#00b9c6ff" }
        }
    }
    Timer {
        id: next
        interval: 1500
        running: !(root.scene?.still ?? true)
        onTriggered: {
            strike.high = 0.55 + 0.45 * Math.random();
            strike.start();
            interval = 8000 + 17000 * Math.random();
            restart();
        }
    }
    SequentialAnimation {
        id: strike
        property real high: 1
        NumberAnimation { target: root.scene; property: "flash"; to: strike.high * 0.7; duration: 70 }
        NumberAnimation { target: root.scene; property: "flash"; to: strike.high * 0.25; duration: 130 }
        NumberAnimation { target: root.scene; property: "flash"; to: strike.high; duration: 80 }
        NumberAnimation { target: root.scene; property: "flash"; to: 0; duration: 900; easing.type: Easing.OutQuad }
    }
    Component.onDestruction: if (scene) scene.flash = 0
}
