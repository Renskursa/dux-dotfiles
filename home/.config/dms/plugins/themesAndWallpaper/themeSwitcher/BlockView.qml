import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../../widgets-shared"
import "../../../widgets-shared/logic.js" as Blocks

// A rule as blocks: when, only if, do. What it makes of them is code (logic.js), which can be seen and written on next to this.
DFlickable {
    id: root

    property var it: Blocks.blank("")
    property var widgets: [] // names
    property var themes: []  // { name, title }
    signal changed(var it)

    // What there is to ask for of this widget: the named ones, then all else that it has, then what is the same for all.
    // Not bound, or it would be worked out anew with all that changes in the widget.
    property var values: []
    readonly property string about: it.for
    onAboutChanged: gather()
    Component.onCompleted: gather()
    function gather(): void {
        const live = Scene.widgets.find(w => w?.card && about && (w.card.pluginData?.widget ?? "") === about)?.card ?? null;
        const named = Blocks.values[about] ?? [], more = [];
        for (const key in live ?? {}) {
            if (key in plain || /^_|^(default|min|widget)(Width|Height)$|^(pluginId|instanceId|lockScreen|isInstance|editing|shown|showing|padding)$/.test(key) || named.some(n => n[1] === "card." + key))
                continue;
            const kind = { string: "text", number: "number", boolean: "yes" }[typeof live[key]];
            if (kind)
                more.push([key, "card." + key, kind]);
        }
        values = [...named, ...Blocks.always, ...more].map(v => ({ text: v[0], code: v[1], kind: v[2] }));
    }
    readonly property Item plain: Item { visible: false }

    function copy(): var {
        return JSON.parse(JSON.stringify(it));
    }
    function set(key: string, value: var): void {
        const next = copy();
        next[key] = value;
        if (key === "when" && value === "while" && !next.value)
            next.value = values[0];
        changed(next);
    }
    function row(list: string, index: int, change: var): void {
        const next = copy();
        Object.assign(next[list][index], change);
        changed(next);
    }
    function drop(list: string, index: int): void {
        const next = copy();
        next[list].splice(index, 1);
        changed(next);
    }

    clip: true
    contentHeight: all.height + 24

    component Title: Label {
        topPadding: 18
        bottomPadding: 6
        color: Theme.primary
        font.weight: Font.DemiBold
    }
    component Choice: DDropdown {
        property var pairs: [] // [id, what it is]
        property string chosen: ""
        signal picked(string id)
        dropdownWidth: width
        options: pairs.map(p => p[1])
        readonly property string now: pairs.find(p => p[0] === chosen)?.[1] ?? pairs[0]?.[1] ?? ""
        onNowChanged: currentValue = now
        Component.onCompleted: currentValue = now
        onValueChanged: value => {
            const id = pairs.find(p => p[1] === value)?.[0];
            if (id !== undefined && id !== chosen)
                picked(id);
        }
    }
    // A number or text to type, or one of the theme's settings, which is kept as "=id"
    component Entry: Row {
        id: entry
        property string label: ""
        property string unit: ""
        property var value: ""
        property string kind: "text" // number, text, colour
        signal picked(var value)
        readonly property bool linked: /^=\w+$/.test(String(value ?? ""))
        property bool linkable: true
        readonly property var settings: Themes.options.filter(o => entry.kind === "number" ? o.kind === "number" : entry.kind === "colour" ? o.kind === "colour" : ["text", "choice", "colour", "number"].includes(o.kind))
        spacing: 8
        height: 44
        Label { id: name; anchors.verticalCenter: parent.verticalCenter; text: entry.label; visible: text !== "" }
        Rectangle {
            visible: entry.kind === "colour"
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: /^#[0-9a-f]{6,8}$/i.test(shown) ? shown : "transparent"
            border { width: 1; color: Theme.outline }
            readonly property string shown: entry.linked ? String(Themes.options.find(o => "=" + o.id === entry.value)?.value ?? "") : String(entry.value ?? "")
        }
        DTextField {
            visible: !entry.linked
            anchors.verticalCenter: parent.verticalCenter
            width: entry.width - (name.visible ? name.width + 8 : 0) - (entry.kind === "colour" ? 34 : 0) - (unit.visible ? unit.width + 8 : 0) - (link.visible ? link.width + 8 : 0)
            text: entry.linked ? "" : String(entry.value ?? "")
            placeholderText: entry.kind === "colour" ? "#d3171c" : ""
            onEditingFinished: {
                const now = entry.kind === "number" ? text.trim().replace(",", ".") : text;
                if (!entry.linked && now !== String(entry.value ?? "") && (entry.kind !== "number" || isFinite(Number(now))))
                    entry.picked(entry.kind === "number" ? Number(now) : now);
            }
        }
        Label {
            visible: entry.linked
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, entry.width - 120)
            elide: Text.ElideRight
            color: Theme.primary
            text: Themes.options.find(o => "=" + o.id === entry.value)?.text ?? "A setting that is gone"
        }
        Label { id: unit; visible: text !== "" && !entry.linked; anchors.verticalCenter: parent.verticalCenter; text: entry.unit.trim(); color: Theme.surfaceVariantText }
        DActionButton {
            id: link
            visible: entry.linkable && (entry.linked || entry.settings.length > 0)
            anchors.verticalCenter: parent.verticalCenter
            iconName: entry.linked ? "link_off" : "link"
            tooltipText: entry.linked ? "A value of its own" : "Use one of the theme's settings; again for the next"
            buttonSize: 32
            onClicked: entry.linked ? next() : entry.picked("=" + entry.settings[0].id)
            function next(): void {
                const at = entry.settings.findIndex(o => "=" + o.id === entry.value);
                at >= 0 && at < entry.settings.length - 1 ? entry.picked("=" + entry.settings[at + 1].id) : entry.picked(entry.settings[at]?.value ?? 0);
            }
        }
    }
    // Something that can be asked, and for a condition what it should be
    component Question: Column {
        id: ask
        property var value: null // { text, code, kind }
        property string way: ""
        property var to: ""
        property bool compared: true
        property int index: -1
        signal picked(var change)
        readonly property bool custom: value !== null && !root.values.some(v => v.code === value.code)
        readonly property string kind: value?.kind ?? "yes"
        spacing: 4
        Flow {
            width: parent.width
            spacing: 8
            Choice {
                width: 250
                enableFuzzySearch: true
                pairs: [["", "Choose…"], ...root.values.map(v => [v.code, v.text]), ["?", Blocks.own]]
                chosen: ask.custom ? "?" : ask.value?.code ?? ""
                onPicked: id => ask.picked({ value: id === "?" ? { text: Blocks.own, code: "false", kind: "yes" } : id ? root.values.find(v => v.code === id) : null, way: "", to: "" })
            }
            Choice {
                visible: ask.custom
                width: 130
                pairs: [["yes", "Yes or no"], ["number", "A number"], ["text", "Text"]]
                chosen: ask.kind
                onPicked: id => ask.picked({ value: Object.assign({}, ask.value, { kind: id }), way: "" })
            }
            Choice {
                visible: ask.compared && ask.value !== null
                width: 140
                pairs: Blocks.ways[ask.kind]
                chosen: ask.way
                onPicked: id => ask.picked({ way: id })
            }
            Entry {
                visible: ask.compared && ask.value !== null && ask.kind !== "yes"
                width: 170
                kind: ask.kind
                value: ask.to
                onPicked: value => ask.picked({ to: value })
            }
        }
        DTextField {
            visible: ask.custom
            width: parent.width
            text: ask.value?.code ?? ""
            font.family: Theme.monoFontFamily
            onEditingFinished: if (ask.custom && text.trim() && text !== ask.value.code) ask.picked({ value: Object.assign({}, ask.value, { code: text.trim() }) })
        }
    }
    component Block: Rectangle {
        default property alias inside: inner.data
        property string icon: ""
        width: parent?.width ?? 0
        height: inner.height + 20
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh
        Icon { x: 14; y: 20; name: parent.icon; size: 22; color: Theme.primary }
        Column { id: inner; x: 50; y: 10; width: parent.width - 62; spacing: 6 }
    }

    Column {
        id: all
        width: parent.width - 10
        spacing: 8

        Title { topPadding: 0; text: "For" }
        Block {
            icon: "widgets"
            Choice {
                width: 320
                pairs: [["", "Every widget"], ...[...new Set([...root.widgets, root.it.for])].filter(Boolean).map(w => [w, w])]
                chosen: root.it.for
                onPicked: id => root.set("for", id)
            }
        }

        Title { text: "When" }
        Block {
            icon: "bolt"
            Choice {
                width: 320
                pairs: Blocks.moments
                chosen: root.it.when
                onPicked: id => root.set("when", id)
            }
            Question {
                visible: root.it.when === "change" || root.it.when === "while"
                width: parent.width
                compared: root.it.when === "while"
                value: root.it.value
                way: root.it.way ?? ""
                to: root.it.to ?? ""
                onPicked: change => root.changed(Object.assign(root.copy(), change))
            }
            Entry { visible: root.it.when === "every"; width: 260; label: "Every"; kind: "number"; unit: "seconds"; value: root.it.every; onPicked: value => root.set("every", value) }
            Entry { visible: root.it.when !== "while"; width: 260; label: "It lasts"; kind: "number"; unit: "seconds"; value: root.it.hold; onPicked: value => root.set("hold", value) }
        }

        Title { text: "Only if"; visible: root.it.only.length > 0 }
        Repeater {
            model: root.it.only.length
            Block {
                id: condition
                required property int index
                readonly property var it: root.it.only[index] ?? { value: null }
                icon: "filter_alt"
                Question {
                    width: parent.width - 40
                    value: condition.it.value
                    way: condition.it.way ?? ""
                    to: condition.it.to ?? ""
                    onPicked: change => root.row("only", condition.index, change)
                }
                DActionButton { parent: condition; anchors { right: parent.right; top: parent.top; margins: 12 } iconName: "close"; tooltipText: "Take it out"; buttonSize: 32; onClicked: root.drop("only", condition.index) }
            }
        }
        DButton { text: "Only if…"; iconName: "add"; variant: "text"; onClicked: root.set("only", [...root.it.only, { value: root.values[0], way: "", to: "" }]) }

        Title { topPadding: 4; text: "Do" }
        Repeater {
            model: root.it.acts.length
            Block {
                id: step
                required property int index
                readonly property var it: root.it.acts[index] ?? Blocks.fresh("redact")
                readonly property var about: Blocks.deed(it.do)
                icon: about[2]
                Flow {
                    width: parent.width - 40
                    spacing: 8
                    Choice {
                        width: 220
                        pairs: Blocks.deeds.map(d => [d[0], d[1]])
                        chosen: step.it.do
                        onPicked: id => {
                            const next = root.copy();
                            next.acts[step.index] = Object.assign(Blocks.fresh(id), step.it.after ? { after: step.it.after } : {}, step.it.pace ? { pace: step.it.pace } : {});
                            root.changed(next);
                        }
                    }
                    Choice { width: 120; visible: !["notify", "run", "theme", "redact", "code"].includes(step.it.do); pairs: Blocks.paces; chosen: step.it.pace ?? ""; onPicked: id => root.row("acts", step.index, { pace: id }) }
                    Entry { width: 190; linkable: false; label: "After"; kind: "number"; unit: "s"; value: step.it.after ?? 0; onPicked: value => root.row("acts", step.index, { after: Math.max(0, Number(value) || 0) }) }
                }
                Flow {
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: step.about[3].filter(f => f[2] !== "theme")
                        Entry {
                            required property var modelData
                            width: modelData[2] === "text" ? step.width - 70 : 230
                            label: modelData[1]
                            kind: modelData[2]
                            unit: modelData[6] ?? ""
                            value: step.it[modelData[0]] ?? modelData[3]
                            onPicked: value => root.row("acts", step.index, { [modelData[0]]: typeof value === "number" && modelData.length > 4 ? Math.max(modelData[4], Math.min(modelData[5], value)) : value })
                        }
                    }
                    Choice { visible: step.it.do === "theme"; width: 260; pairs: [["", "Choose…"], ...root.themes.map(t => [t.name, t.title])]; chosen: step.it.name ?? ""; onPicked: id => root.row("acts", step.index, { name: id }) }
                }
                DActionButton { parent: step; visible: root.it.acts.length > 1; anchors { right: parent.right; top: parent.top; margins: 12 } iconName: "close"; tooltipText: "Take it out"; buttonSize: 32; onClicked: root.drop("acts", step.index) }
            }
        }
        DButton { text: "And do…"; iconName: "add"; variant: "text"; onClicked: root.set("acts", [...root.it.acts, Blocks.fresh("fade")]) }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            text: "In a text, {card.title} or {hour} is what that says at the time. The link next to a value takes it from the theme's settings."
        }
    }
}
