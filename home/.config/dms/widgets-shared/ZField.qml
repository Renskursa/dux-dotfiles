import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A z-index to type. Empty is the usual one, which then shows in grey.
DTextField {
    id: root

    property var chosen // a number, or undefined
    property real usual: 0
    signal picked(var z)

    width: 64
    placeholderText: String(usual)
    hidePlaceholderOnFocus: false
    maximumLength: 5
    validator: RegularExpressionValidator { regularExpression: /-?\d*([.,]\d*)?/ }
    text: Number.isFinite(chosen) ? String(chosen) : ""
    onChosenChanged: text = Number.isFinite(chosen) ? String(chosen) : ""
    onEditingFinished: {
        const z = text.trim() === "" ? undefined : Number(text.replace(",", "."));
        if (z !== (chosen ?? undefined) && !Number.isNaN(z))
            picked(z);
    }
}
