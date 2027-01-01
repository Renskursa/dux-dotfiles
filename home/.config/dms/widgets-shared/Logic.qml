import QtQuick

// The rules for a widget, of the theme in use and your own, and what they come to all together. Behind.qml has one for each widget.
Item {
    id: root

    property var card: null
    property Item widget: null
    readonly property var files: card && !(card.lockScreen ?? false) ? Themes.rules(card.pluginData?.widget ?? "") : []
    readonly property var acts: {
        made;
        const all = [];
        for (let i = 0; i < every.count; i++)
            for (const child of every.itemAt(i)?.item?.children ?? [])
                if ("moveX" in child && "redact" in child)
                    all.push(child);
        return all;
    }
    property int made: 0 // counts the rules, so that the above looks again
    function sum(what: var, start: real): real {
        return acts.reduce(what, start);
    }
    readonly property real shown: sum((all, a) => all * a.shown * (1 - a.blink * (0.5 - 0.5 * Math.cos(a.way * 2 * Math.PI))), 1)
    readonly property real size: sum((all, a) => all * a.size * (1 + a.swell * (0.5 - 0.5 * Math.cos(a.way * 2 * Math.PI))), 1)
    readonly property real turn: sum((all, a) => all + a.turn, 0)
    readonly property real moveX: sum((all, a) => all + a.moveX + a.shake * a.wave, 0)
    readonly property real moveY: sum((all, a) => all + a.moveY, 0)

    Repeater {
        id: every
        model: root.files
        onItemAdded: root.made++
        onItemRemoved: root.made++
        Code {
            required property string modelData
            readonly property Item widget: root.widget
            anchors.fill: parent
            card: root.card
            path: modelData
        }
    }
}
