import QtQuick
import "skies.js" as Skies

// The weather between the wall and whoever stands in front, and with front set, what of it drifts before them.
Item {
    id: root

    property var scene: null
    property string kind: ""
    property real wind: 0
    property bool day: true
    property bool front: false
    readonly property var look: {
        const all = Object.assign({}, Skies.looks[kind]);
        for (const effect in Skies.effects)
            if (!scene?.on(effect))
                Skies.effects[effect].forEach(part => delete all[part]);
        return all;
    }
    readonly property real blow: Math.max(wind, look.wind ?? 0)
    // Fog takes on a little of the wallpaper's own light.
    readonly property color haze: Qt.tint("#c9c6cb", Qt.alpha(root.scene?.lampColor ?? "#ffffff", 0.22))

    // Every step has the whole screen drawn anew, so use the wallpaper's rate; clouds and fog are soft and need fewest.
    readonly property bool shared: scene?.alive || scene?.dusty || false // then with the clock of the wallpaper's own movement
    readonly property real time: shared ? scene.time : own
    property real own: 40
    Timer {
        readonly property int rate: root.scene?.rate ?? Scene.fps
        interval: 1000 / Math.max(1, (root.look.dust ?? 0) > 0 ? rate : Math.min(rate, 12))
        repeat: true
        running: !root.shared && !(root.scene?.still ?? true) && root.visible && ["dust", "shade", "mist", "front"].some(k => (root.look[k] ?? 0) > 0)
        onTriggered: root.own += interval / 1000
    }

    component Part: Loader {
        anchors.fill: parent
        property real amount: 0
        active: amount > 0
        opacity: Math.min(1, amount)
    }

    // === Behind them ===
    Rectangle {
        anchors.fill: parent
        visible: !root.front && opacity > 0
        color: "#05060a"
        opacity: root.look.dim ?? 0
    }
    Part {
        amount: root.front ? 0 : root.look.shade ?? 0
        sourceComponent: Mist { picture: "cloud.png"; tint: "#030408"; time: root.time; pace: 14 + root.blow * 0.6; stretch: 1.7 }
    }
    Part {
        amount: root.front || root.scene?.dusty ? 0 : root.look.dust ?? 0
        sourceComponent: Dust { scene: root.scene; time: root.time; day: root.day }
    }
    Part {
        amount: root.front ? 0 : (root.look.mist ?? 0) * 0.62
        sourceComponent: Mist { tint: root.haze; time: root.time; pace: 9 + root.blow * 0.7; stretch: 1.3 }
    }
    Part {
        amount: root.front ? 0 : 1
        active: !root.front && ["rain", "snow", "hail"].some(k => (root.look[k] ?? 0) > 0)
        sourceComponent: Precipitation { scene: root.scene; look: root.look; wind: root.blow }
    }
    Part {
        amount: root.front || !root.look.lightning ? 0 : 1
        sourceComponent: Lightning { scene: root.scene }
    }

    // === Before them ===
    Part {
        amount: root.front ? (root.look.front ?? 0) * 0.75 : 0
        sourceComponent: Mist { tint: root.haze; time: root.time; pace: 15 + root.blow; stretch: 2; mirrored: false }
    }
}
