import QtQuick
import QtQuick.Particles

// What falls between the wall and whoever stands in front: small and slow far away, larger and faster up close.
Item {
    id: root

    property var scene: null
    property var look: ({})
    property real wind: 0
    // Against a bright sky everything that falls looks dark.
    readonly property bool bright: (scene?.tone(0, 0, width, height) ?? 0) > 0.55
    readonly property real pace: look.pace ?? 1
    readonly property real snow: look.snow ?? 0
    readonly property real rain: look.rain ?? 0
    readonly property real hail: look.hail ?? 0

    ParticleSystem {
        id: sky
        paused: root.scene?.still ?? true
    }

    ImageParticle {
        system: sky
        groups: ["snow"]
        source: "flake.png"
        color: root.bright ? "#8295ad" : "#fff4f2"
        colorVariation: 0
        alpha: 0.7
        alphaVariation: 0.25
        entryEffect: ImageParticle.Fade
    }
    ImageParticle {
        system: sky
        groups: ["rain"]
        source: "drop.png"
        color: root.bright ? "#4d6a80" : "#cfe3ee"
        alpha: root.look.fine ? 0.28 : 0.4
        alphaVariation: 0.15
        autoRotation: true
        entryEffect: ImageParticle.None
    }
    ImageParticle {
        system: sky
        groups: ["hail"]
        source: "flake.png"
        color: root.bright ? "#74879c" : "#f4f8ff"
        alpha: 0.95
        alphaVariation: 0.05
        entryEffect: ImageParticle.None
    }
    Wander {
        system: sky
        groups: ["snow"]
        xVariance: 60
        pace: 40
        affectedParameter: Wander.Velocity
    }

    // Everything leans to the left with the wind, so it has to start further to the right.
    component Fall: Emitter {
        required property var modelData
        property real lean: 0
        property real amount: 1
        property real uneven: 0.1
        property real spread: 0.6
        readonly property real speed: modelData.speed * root.pace
        readonly property real slope: Math.tan(lean * Math.PI / 180)
        system: sky
        x: -root.width * 0.05
        y: -modelData.size
        width: root.width * 1.1 + root.height * slope
        height: 1
        emitRate: modelData.rate * amount * width / 2600 // as dense on every screen
        lifeSpan: (root.height + 2 * modelData.size) / speed * 1150
        startTime: lifeSpan
        size: modelData.size
        sizeVariation: modelData.size * 0.35
        velocity: AngleDirection { angle: 90 + lean; angleVariation: spread; magnitude: speed / Math.cos(lean * Math.PI / 180); magnitudeVariation: magnitude * uneven }
    }

    Repeater {
        model: root.snow > 0 ? [{ size: 5, speed: 42, rate: 13 }, { size: 9, speed: 68, rate: 13 }, { size: 16, speed: 105, rate: 8 }, { size: 34, speed: 165, rate: 1.6 }] : []
        Fall { group: "snow"; amount: root.snow; lean: Math.min(58, 5 + root.wind * 1.1); spread: 9; uneven: 0.15 }
    }
    Repeater {
        model: root.rain <= 0 ? [] : root.look.fine ? [{ size: 26, speed: 620, rate: 190 }, { size: 40, speed: 760, rate: 90 }] : [{ size: 46, speed: 900, rate: 150 }, { size: 90, speed: 1300, rate: 90 }]
        Fall { group: "rain"; amount: root.rain; lean: Math.min(26, 4 + root.wind * 0.4) }
    }
    Repeater {
        model: root.hail > 0 ? [{ size: 10, speed: 820, rate: 170 }, { size: 17, speed: 1050, rate: 80 }] : []
        Fall { group: "hail"; amount: root.hail; lean: Math.min(20, 3 + root.wind * 0.3); spread: 2 }
    }
}
