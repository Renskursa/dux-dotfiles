import QtQuick
import QtQuick.Effects
import "../widgets-shared"
import "../plugins/ownCard/clockCard/faces"

// Digits that light up when the beam of a lighthouse passes.
// instead: digits
// part beam: Digits light up in the beam
// part dim: Dim in the dark
Item {
    id: root
    property var clock: parent.clock
    readonly property bool dark: clock.scene?.beaming ?? false
    readonly property bool lights: dark && clock.has("beam")

    Digits { anchors.fill: parent; clock: root.clock; opacity: root.dark && root.clock.has("dim") ? 0.6 : 1 }
    Item {
        id: lit
        anchors.fill: parent
        visible: false
        layer.enabled: root.lights
        Digits { anchors.fill: parent; clock: root.clock; color: "#ffffff"; minutesColor: "#ffffff"; supportingColor: "#ffffff" }
    }
    Item {
        id: beam
        anchors.fill: parent
        visible: false
        clip: true
        layer.enabled: root.lights
        Beam { anchors.fill: parent; scene: root.clock.scene; at: root.clock.origin; strength: 1 }
    }
    MultiEffect {
        anchors.fill: parent
        visible: root.lights
        source: lit
        autoPaddingEnabled: false
        maskEnabled: true
        maskSource: beam
        maskThresholdMin: 0.26
        maskSpreadAtMin: 0.35
    }
}
