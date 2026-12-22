import QtQuick
import qs.DCommon.Widgets

// Dux's own digits, in one row or two.
DClockFace {
    id: face
    property var clock: null
    property bool rows: false

    // Qt draws very large letters with visible corners. Following the curves instead leaves marks where the strokes of a
    // 6 or 9 overlap; the font's own drawing has neither.
    function smoothen(item: Item): void {
        for (const child of item.children) {
            if (child instanceof Text)
                child.renderType = Text.NativeRendering;
            smoothen(child);
        }
    }
    Component.onCompleted: smoothen(face)

    hours: clock.hours
    minutes: clock.minutes
    dateText: clock.below
    stacked: rows
    color: clock.accent
    minutesColor: rows ? clock.text : clock.accent
    supportingColor: clock.text
    weight: rows ? 800 : 600
    rounded: rows
}
