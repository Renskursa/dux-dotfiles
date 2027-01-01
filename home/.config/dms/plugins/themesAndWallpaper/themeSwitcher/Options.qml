import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../../widgets-shared"

// The settings of the theme in use (options.json in its folder), and new ones for its code and logic to ask for
Column {
    id: root
    width: parent?.width ?? 0

    Repeater {
        model: Themes.options.length
        Item {
            id: row
            required property int index
            readonly property var it: Themes.options[index] ?? { id: "", text: "", kind: "" }
            readonly property bool mine: !it.basic
            width: root.width
            height: it.kind === "number" ? 72 : 48
            Label {
                id: name
                y: 12
                width: row.it.kind === "number" ? parent.width - 84 : parent.width * 0.5
                text: row.it.text || row.it.id
                elide: Text.ElideRight
            }
            DSlider {
                visible: row.it.kind === "number"
                y: 34
                width: parent.width
                height: 36
                minimum: row.it.min ?? 0
                maximum: row.it.max ?? 100
                value: Number(row.it.value) || 0
                unit: row.it.unit ?? ""
                onSliderDragFinished: value => Themes.choose(row.it.id, value)
            }
            DToggle { visible: row.it.kind === "yes"; anchors { right: undo.left; rightMargin: 8 } y: 8; checked: row.it.value === true; onToggled: on => Themes.choose(row.it.id, on) }
            DDropdown {
                visible: row.it.kind === "choice"
                anchors { right: undo.left; rightMargin: 4 }
                width: 170
                dropdownWidth: 170
                options: row.it.choices ?? []
                currentValue: String(row.it.value ?? "")
                onValueChanged: value => Themes.choose(row.it.id, value)
            }
            Rectangle {
                visible: row.it.kind === "colour"
                anchors { right: field.left; rightMargin: 8; verticalCenter: field.verticalCenter }
                width: 26
                height: 26
                radius: 13
                color: /^#[0-9a-f]{6,8}$/i.test(row.it.value) ? row.it.value : "transparent"
                border { width: 1; color: Theme.outline }
            }
            DTextField {
                id: field
                visible: row.it.kind === "colour" || row.it.kind === "text"
                anchors { right: undo.left; rightMargin: 4 }
                width: row.it.kind === "colour" ? 110 : 150
                text: String(row.it.value ?? "")
                onEditingFinished: if (visible && text !== String(row.it.value ?? "") && (row.it.kind !== "colour" || /^#([0-9a-f]{6}|[0-9a-f]{8})$/i.test(text))) Themes.choose(row.it.id, text)
            }
            DActionButton {
                id: undo
                readonly property bool there: row.mine || row.it.id in Themes.values
                property bool sure: false
                anchors.right: parent.right
                y: 4
                width: 36
                opacity: there ? 1 : 0
                enabled: there
                iconName: row.mine ? (sure ? "delete_forever" : "delete") : "restart_alt"
                iconColor: sure ? Theme.error : Theme.surfaceVariantText
                tooltipText: row.mine ? (sure ? "Delete it" : "Delete this setting. Code asks for it as " + row.it.id) : "As it was"
                buttonSize: 36
                onClicked: row.mine && !sure ? sure = true : Themes.choose(row.it.id, undefined)
            }
        }
    }

    DButton { visible: !fresh.visible; text: "Add a setting"; iconName: "add"; variant: "text"; onClicked: fresh.visible = true }
    Column {
        id: fresh
        visible: false
        width: parent.width
        spacing: 8
        DTextField { id: called; width: parent.width; placeholderText: "What is it? Such as: Colour of the sign"; maximumLength: 40 }
        Row {
            spacing: 8
            DDropdown { id: kind; width: 150; dropdownWidth: 150; options: ["Number", "On or off", "Colour", "Text"]; currentValue: "Number"; onValueChanged: value => currentValue = value }
            DButton {
                text: "Add"
                enabled: called.text.trim() !== ""
                onClicked: {
                    // A name for code: "Colour of the sign" is colourOfTheSign
                    const words = called.text.normalize("NFD").replace(/[^a-zA-Z0-9 ]/g, "").trim().split(/\s+/).map(w => w.toLowerCase());
                    const base = words.map((w, i) => i ? w[0].toUpperCase() + w.slice(1) : w).join("").replace(/^(\d|$)/, "s$1");
                    let id = base;
                    for (let i = 2; Themes.options.some(o => o.id === id); i++)
                        id = base + i;
                    Themes.keep([...Themes.own, Object.assign({ id: id, text: called.text.trim() }, { "Number": { kind: "number", value: 50, min: 0, max: 100 }, "On or off": { kind: "yes", value: true }, "Colour": { kind: "colour", value: "#d3171c" }, "Text": { kind: "text", value: "" } }[kind.currentValue])]);
                    called.text = "";
                    fresh.visible = false;
                }
            }
            DButton { text: "Cancel"; variant: "text"; onClicked: fresh.visible = false }
        }
    }
}
