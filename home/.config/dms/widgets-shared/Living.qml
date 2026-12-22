import QtQuick

// Brings somebody in the wallpaper to life: breath, hair and cloth in the wind, a head that turns a little, a blink
// now and then. What moves how much is a small picture, named in scene.json as "motion" of a subject; solid parts
// have one value all over there, so they never bend.
ShaderEffect {
    id: root

    required property var scene
    required property var motion
    required property Image source
    property bool light: false // the light on them: has closed eyes of its own, or does not blink

    readonly property string shut: (light ? motion.eyes?.light : motion.eyes?.file) ?? ""
    readonly property bool ready: maps.status === Image.Ready && (!shut || lids.status === Image.Ready)
    Image { id: maps; visible: false; asynchronous: true; source: root.scene.file(root.motion.file) }
    Image { id: lids; visible: false; asynchronous: true; source: root.shut ? root.scene.file(root.shut) : "" }
    property var map: maps
    property var closed: lids

    readonly property real phase: root.scene.phase
    readonly property real turn: root.scene.tilt
    readonly property point lift: root.scene.lift
    readonly property real lid: root.shut ? blink(root.scene.time) : 0
    // Once in every 4.6 seconds, at any moment of them; sometimes twice.
    function blink(time: real): real {
        const turn = Math.floor(time / 4.6), any = k => Math.abs(Math.sin(turn * 12.9898 + k) * 43758.5453) % 1;
        const since = time - 4.6 * turn - any(0) * 3.8;
        const closing = t => Math.max(0, Math.min(t / 0.07, (0.24 - t) / 0.13, 1));
        return Math.max(closing(since), any(1) > 0.8 ? closing(since - 0.42) : 0);
    }

    readonly property point rims: Qt.point(0.5 / maps.implicitHeight, 0.5 / Math.max(1, lids.implicitHeight))
    readonly property size size: Qt.size(source.implicitWidth, source.implicitHeight)
    readonly property point pivot: Qt.point(...motion.pivot)
    readonly property rect eyes: Qt.rect(...(motion.eyes?.box ?? [0, 0, 1, 1]))
    readonly property real steps: motion.eyes?.steps ?? 1
    readonly property vector3d windLow: Qt.vector3d(...motion.wind[0])
    readonly property vector3d windHigh: Qt.vector3d(...motion.wind[1])
    readonly property vector3d bodyLow: Qt.vector3d(...motion.body[0])
    readonly property vector3d bodyHigh: Qt.vector3d(...motion.body[1])
    fragmentShader: Qt.resolvedUrl("shaders/living.frag.qsb")
}
