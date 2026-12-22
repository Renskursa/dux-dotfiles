import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Common

// The card behind the desktop widgets: the wallpaper blurred, the playing album's colours over it, and a
// dark tint that keeps text readable on any cover. In the wallpaper scene the side facing the light
// catches it, and the glass is drawn here so that whoever is in the wallpaper can stand in front of it.
Item {
    id: root

    property string mode: "art" // art, surface, stone or none
    property real tint: 0.15
    property real transparency: 0
    opacity: 1 - transparency
    // Where the card is. The lock screen has no compositor blur: give the picture behind the card there.
    property string screenName: ""
    property point at: Qt.point(0, 0)
    property Item backdrop: null

    readonly property bool stone: mode === "stone"
    readonly property real radius: stone ? 4 : Math.min(Theme.cornerRadiusXL, height / 2)
    readonly property bool glass: mode !== "none" && !stone && tint < 1 && transparency < 1
    readonly property var scene: backdrop ? null : Scene.of(screenName)
    readonly property bool inScene: scene?.inLayers ?? false
    // A bright wallpaper needs darker glass under light text, and in light mode it is the other way round.
    readonly property real tone: scene?.tone(at.x, at.y, width, height) ?? 0
    readonly property real shade: {
        const own = Theme.hostSurface.hslLightness;
        const wanted = own < 0.5 ? Math.min(tone, 0.34) : scene?.info?.tone ? Math.max(tone, 0.8) : tone;
        return Math.max(tint, Math.min(0.9, Math.abs(own - tone) > 0.05 ? (wanted - tone) / (own - tone) : 0));
    }
    // Text colours for whatever sits on the card.
    readonly property color accent: art.item?.accent ?? Theme.primary
    readonly property color accentContainer: art.item?.accentContainer ?? Theme.primaryContainer
    // Not named "on...": QML takes that for a signal handler and leaves the colour black.
    readonly property color accentText: readableOn(accentContainer)

    function contrast(one: color, other: color): real {
        const linear = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        const [a, b] = [one, other].map(c => 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b) + 0.05);
        return Math.max(a, b) / Math.min(a, b);
    }
    // Whichever of the theme's light and dark text stands out more.
    function readableOn(background: color): color {
        return contrast(Theme.surfaceText, background) >= contrast(Theme.surface, background) ? Theme.surfaceText : Theme.surface;
    }

    // === Blur by the compositor, where the card draws none itself ===
    readonly property var panel: QsWindow.window
    readonly property bool compositorBlur: glass && visible && !backdrop && !inScene

    readonly property point inWindow: Place.inWindow(root)
    Region {
        id: blurRegion
        x: root.inWindow.x
        y: root.inWindow.y
        width: root.width
        height: root.height
        radius: root.radius
    }

    function applyBlur(): void {
        if (!backdrop)
            Place.blur(panel, blurRegion, compositorBlur);
    }
    onPanelChanged: applyBlur()
    onCompositorBlurChanged: applyBlur()
    Component.onCompleted: applyBlur()
    Component.onDestruction: Place.blur(panel, blurRegion, false)

    // === Glass drawn here ===
    Loader {
        anchors.fill: parent
        active: root.glass && (root.backdrop !== null || root.inScene)
        sourceComponent: Item {
            Item {
                id: behindCard
                anchors.fill: parent
                clip: true
                visible: false
                layer.enabled: true
                // Small on purpose: it is blurred.
                layer.textureSize: Qt.size(Math.ceil(root.width / 2), Math.ceil(root.height / 2))
                layer.smooth: true

                ShaderEffectSource {
                    anchors.fill: parent
                    visible: root.backdrop !== null
                    sourceItem: root.backdrop
                    sourceRect: Qt.rect(root.at.x, root.at.y, root.width, root.height)
                }
                Image {
                    visible: root.inScene
                    readonly property rect frame: root.scene?.frame ?? Qt.rect(0, 0, 0, 0)
                    x: frame.x - root.at.x
                    y: frame.y - root.at.y
                    width: frame.width
                    height: frame.height
                    source: root.scene?.file("glass.jpg") ?? ""
                    asynchronous: true
                    smooth: true
                }
            }
            Rectangle {
                id: cardShape
                anchors.fill: parent
                radius: root.radius
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: behindCard
                autoPaddingEnabled: false
                blurEnabled: root.backdrop !== null
                blur: 1
                blurMax: 64
                maskEnabled: true
                maskSource: cardShape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
    }

    Loader {
        id: art
        anchors.fill: parent
        active: root.mode === "art"
        source: "parts/ArtTint.qml"
        onLoaded: item.radius = Qt.binding(() => root.radius)
    }

    Loader {
        anchors.fill: parent
        active: root.stone
        source: "parts/Stone.qml"
    }

    Rectangle {
        anchors.fill: parent
        visible: root.mode !== "none" && !root.stone
        radius: root.radius
        color: Theme.withAlpha(Theme.hostSurface, root.shade)
    }

    // === The scene's light on the side facing it ===
    Loader {
        anchors.fill: parent
        active: (root.scene?.lit ?? false) && root.mode !== "none"
        sourceComponent: Shape {
            id: shine
            preferredRendererType: Shape.CurveRenderer
            opacity: 0.22 + 0.78 * Scene.level

            readonly property point lamp: Qt.point(root.scene.lamp.x - root.at.x, root.scene.lamp.y - root.at.y)
            readonly property real near: Math.hypot(Math.max(0, -lamp.x, lamp.x - width), Math.max(0, -lamp.y, lamp.y - height))
            readonly property real reach: near + Math.max(width, height) * 0.75

            component Falloff: RadialGradient {
                id: falloff
                property real strength: 1
                centerX: shine.lamp.x
                centerY: shine.lamp.y
                centerRadius: shine.reach
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: Theme.withAlpha(root.scene.lampColor, falloff.strength) }
                GradientStop { position: shine.near / shine.reach; color: Theme.withAlpha(root.scene.lampColor, falloff.strength) }
                GradientStop { position: 1; color: Theme.withAlpha(root.scene.lampColor, 0) }
            }

            // A wash over the glass. No outline: the card should be told from the wallpaper by its glass alone.
            ShapePath {
                strokeWidth: -1
                fillGradient: Falloff { strength: 0.2 }
                PathRectangle { width: shine.width; height: shine.height; radius: root.radius }
            }
        }
    }
}
