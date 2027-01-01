import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import "../../../widgets-shared"
import "../../../widgets-shared/tools/Files.js" as Files
import "../../../widgets-shared/samples.js" as Samples
import "../../../widgets-shared/logic.js" as Blocks

// All that is written for a theme, or for all of them: the files on the left, one of them on the right as code, and logic as blocks
// too. Saving shows it on the desktop next to this.
Item {
    id: root

    required property var daemon
    property string theme: "" // or empty for what all of them have
    property string wanted: "" // a file to begin with
    signal made(string path)  // something new, which a widget has to use first
    signal place(string widget)
    signal gone

    readonly property string base: Themes.at(theme)
    readonly property string shared: theme ? "../../../../../.config/dms/widgets-shared" : "../widgets-shared"
    readonly property bool barred: theme !== "" && ["ask", "no"].includes(Themes.all[theme]?.run) // somebody else's code that may not run
    property var files: [] // { path, link }
    property var drafts: ({}) // what is typed and not saved: { path: text }
    property string path: ""
    property string text: "" // as it is saved
    readonly property var file: files.find(f => f.path === path) ?? null
    readonly property bool fixed: (file?.link ?? false) || barred
    readonly property bool dirty: path !== "" && code.text !== text
    readonly property bool logical: /^logic\/[^/]+\.qml$/.test(path)
    property var blocks: null // of the logic that is open, while it can be shown so
    property bool coding: false
    readonly property string lacking: logical && !coding && blocks ? Blocks.lacks(blocks) : ""
    property string problem: ""
    property string news: ""
    property bool sure: false
    readonly property var groups: {
        const about = { look: "Look", logic: "Logic", widgets: "Widgets", clocks: "Clocks", looks: "Cards", wallpapers: "Over the wallpaper" };
        const all = {};
        for (const f of [...files, ...Object.keys(drafts).filter(p => !files.some(f => f.path === p)).map(p => ({ path: p, link: false }))]) {
            const at = f.path.includes("/") ? f.path.split("/")[0] : "";
            const title = about[at] ?? (at ? "Moving picture" : theme ? "The theme itself" : "Settings");
            (all[title] = all[title] ?? []).push(f);
        }
        return ["Logic", "Look", "Cards", "Clocks", "Widgets", "Over the wallpaper", "The theme itself", "Settings", "Moving picture"].filter(t => all[t]).map(t => ({ title: t, files: all[t] }));
    }

    function called(path: string): string {
        const name = path.replace(/^[^/]+\//, "");
        const kind = id => Widgets.kinds[id]?.name ?? Object.keys(Widgets.copies).find(c => Widgets.copies[c] === id) ?? id;
        return name.replace(/\.qml$/, "").replace(/^clock$/, "Clock").replace(/(^|\/)([a-zA-Z]+Card)$/, (_, before, id) => before + kind(id));
    }
    function off(path: string): bool {
        return Themes.all[theme]?.logic.find(l => path === `logic/${l.name}.qml`)?.off ?? false;
    }

    // === Files ===
    // What is not saved waits in the daemon, also when this is closed.
    property string before: ""
    onThemeChanged: {
        leave();
        arrive();
    }
    Component.onCompleted: arrive()
    Component.onDestruction: leave()
    function leave(): void {
        if (path)
            keep();
        daemon.drafts[before] = drafts;
    }
    function arrive(): void {
        path = code.text = text = problem = news = "";
        before = theme;
        drafts = daemon.drafts[theme] ?? {};
        list();
    }
    function list(): void {
        lister.running = false;
        lister.command = [Quickshell.env("HOME") + "/.local/bin/dux-theme", "--files", theme];
        lister.running = true;
    }
    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.files = JSON.parse(text);
                } catch (e) {
                    return;
                }
                if (root.wanted) {
                    root.open(root.wanted);
                    root.wanted = "";
                }
            }
        }
    }
    FileView { id: reader; printErrors: false; blockLoading: true; watchChanges: false }
    FileView {
        id: writer
        printErrors: false
        atomicWrites: true
        blockWrites: true
        onSaveFailed: root.problem = "It could not be saved"
    }
    function keep(): void { // what was typed
        const next = Object.assign({}, drafts);
        if (dirty)
            next[path] = code.text;
        else
            delete next[path];
        drafts = next;
    }
    function open(which: string): void {
        if (path)
            keep();
        path = ""; // so that nothing below takes it for typing
        reader.path = "";
        reader.path = which && files.some(f => f.path === which) ? base + which : "";
        const saved = reader.path ? reader.text() : "";
        code.text = drafts[which] ?? saved;
        text = saved;
        path = which;
        problem = news = "";
        sure = false;
        blocks = logical ? Blocks.read(code.text) : null;
        coding = blocks === null;
    }
    // A new one is only typed until it is saved.
    function begin(which: string, start: string): void {
        if (!files.some(f => f.path === which) && !(which in drafts))
            drafts = Object.assign({}, drafts, { [which]: start });
        open(which);
    }
    function copied(): void { // one that came with the dotfiles stays as it is
        const [, name, end] = /^(.*)(\.\w+)$/.exec(path), now = code.text, looks = /^looks\/([^/]+)(\/.*)$/.exec(path);
        for (let i = 2; ; i++) {
            const free = looks ? `looks/${looks[1]} ${i}${looks[2]}` : `${name} ${i}${end}`;
            if (!files.some(f => f.path === free) && !(free in drafts))
                return begin(free, now);
        }
    }

    function check(): string {
        if (path.endsWith(".json")) {
            try {
                JSON.parse(code.text);
            } catch (e) {
                return String(e.message ?? e);
            }
        } else if (path.endsWith(".qml")) {
            try {
                Qt.createQmlObject(code.text.replace(/\brequired (property var (card|scene))\b/, "$1: null"), trial, Files.url(base + path)).destroy();
            } catch (e) {
                return e.qmlErrors?.map(p => `Line ${p.lineNumber}: ${p.message}`).join("\n") ?? String(e);
            }
        }
        return "";
    }
    Item { id: trial; visible: false; readonly property var card: null; readonly property var clock: null }

    function save(): void {
        if (!path || barred)
            return;
        if (fixed)
            return copied();
        problem = check();
        news = "";
        if (path.endsWith(".json") && problem)
            return; // Dux or the theme would be without it
        const fresh = !files.some(f => f.path === path);
        folder.command = ["mkdir", "-p", (base + path).replace(/\/[^/]*$/, "")];
        folder.then = () => {
            writer.path = base + path;
            writer.setText(code.text);
            writer.waitForJob();
            text = code.text;
            keep();
            if (path.endsWith(".frag"))
                after.run([Quickshell.env("HOME") + "/.local/bin/dux-theme", "--build", theme]);
            else if (path.endsWith(".glsl"))
                after.run([Quickshell.env("HOME") + "/.local/bin/dux-effect", theme]);
            Themes.changed(base + path);
            if (!problem)
                news = path.startsWith("widgets/") ? "Saved." : direct ? "Saved, and on your desktop." : "Saved. Parts that other files use show after Dux has started again.";
            list();
            if (fresh && !problem)
                made(path);
        };
        folder.running = true;
    }
    // Drawn from the file itself, not as a part of something else
    readonly property bool direct: !/^look\/|^\d/.test(path) || /^look\/(clock|\w+Card)\.qml$/.test(path)
    Process {
        id: folder
        property var then: null
        onExited: then?.()
    }
    Process {
        id: after
        function run(what: var): void {
            command = what;
            running = true;
        }
        stdout: StdioCollector { id: said }
        stderr: StdioCollector { id: complaint }
        onExited: status => {
            if (status !== 0) {
                root.news = "";
                root.problem = (complaint.text + said.text).trim().replace(/^.*?:(\d+): /gm, "Line $1: ") || "That did not work";
            } else if (root.path === "transition.frag")
                Quickshell.execDetached(["dms", "ipc", "call", "transition", "use", root.theme]);
        }
    }
    function remove(): void {
        const which = path;
        path = "";
        const next = Object.assign({}, drafts);
        delete next[which];
        drafts = next;
        remover.which = which;
        remover.command = ["rm", "-f", "--", base + which, ...(which === "transition.frag" ? [base + which + ".qsb"] : [])];
        remover.running = true;
        code.text = text = "";
    }
    Process {
        id: remover
        property string which: ""
        onExited: {
            Themes.changed(root.base + which);
            root.list();
        }
    }

    // === New ones ===
    readonly property var kinds: {
        const cards = Object.keys(Samples.cards).map(id => ["Look of " + (Widgets.kinds[id]?.name ?? id), "look/" + id + ".qml", () => Samples.card(id)]);
        return [
            ["Logic", "logic/*.qml", () => Blocks.write(Blocks.blank(""), shared, false)],
            ["Widget", "widgets/*.qml", () => Samples.widgets["New: Text"]],
            ...(theme ? [
                ["Clock", "look/clock.qml", () => Samples.clock], ...cards,
                ["Part for the others", "look/*.qml", () => `import QtQuick\nimport qs.Common\nimport "${shared}"\n\n// Others next to it use it by its name, which begins with a capital.\nRectangle {\n    color: Theme.primary\n    Behavior on color { Move {} }\n}\n`],
                ["How windows open", "effect.glsl", () => template("effect.glsl")],
                ["How workspaces change", "transition.frag", () => template("transition.frag")]
            ] : [["Clock", "clocks/*.qml", () => Samples.clock], ["Over the wallpaper", "wallpapers/*.qml", () => Samples.wallpaper]])
        ];
    }
    function template(name: string): string {
        reader.path = ""; // or it still has the last one
        reader.path = `${Themes.config}widgets-shared/theme/${name}`;
        return reader.text();
    }
    property bool choosing: false
    property var naming: null
    function start(kind: var): void {
        choosing = false;
        if (kind[1].includes("*")) {
            naming = kind;
            title.text = "";
            title.forceActiveFocus();
        } else
            begin(kind[1], kind[2]());
    }
    function name(): void {
        let wished = title.text.replace(/[^\p{L}\p{N} _-]/gu, "").trim() || "New";
        if (naming[1].startsWith("look/"))
            wished = wished.replace(/[^a-zA-Z0-9]/g, "").replace(/^[^a-zA-Z]*(.?)/, (_, c) => (c || "P").toUpperCase());
        const taken = p => files.some(f => f.path === p) || p in drafts;
        let free = naming[1].replace("*", wished);
        for (let i = 2; taken(free); i++)
            free = naming[1].replace("*", naming[1].startsWith("look/") ? wished + i : `${wished} ${i}`);
        const start = naming[2]();
        naming = null;
        begin(free, start);
    }

    // === On the left ===
    Column {
        id: side
        width: 230
        height: parent.height
        spacing: 8
        DButton {
            width: parent.width
            enabled: !root.barred
            text: root.choosing ? "Cancel" : "New"
            iconName: root.choosing ? "close" : "add"
            variant: "tonal"
            onClicked: {
                root.naming = null;
                root.choosing = !root.choosing;
            }
        }
        Column {
            visible: root.choosing
            width: parent.width
            Repeater {
                model: root.kinds
                Rectangle {
                    id: kind
                    required property var modelData
                    width: side.width
                    height: 32
                    radius: 8
                    color: over.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : "transparent"
                    Label { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; elide: Text.ElideRight; font.pixelSize: Theme.fontSizeSmall; text: kind.modelData[0] }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.start(kind.modelData) }
                }
            }
        }
        Row {
            visible: root.naming !== null
            width: parent.width
            spacing: 4
            DTextField { id: title; width: parent.width - 44; placeholderText: "Its name"; maximumLength: 40; onAccepted: root.name(); Keys.onEscapePressed: root.naming = null }
            DActionButton { anchors.verticalCenter: parent.verticalCenter; iconName: "check"; tooltipText: "Begin"; buttonSize: 40; onClicked: root.name() }
        }
        DFlickable {
            width: parent.width
            height: parent.height - y
            clip: true
            contentHeight: tree.height
            Column {
                id: tree
                width: parent.width
                Repeater {
                    model: root.groups
                    Column {
                        id: group
                        required property var modelData
                        width: tree.width
                        Label { text: group.modelData.title; topPadding: 10; bottomPadding: 4; color: Theme.primary; font { pixelSize: Theme.fontSizeSmall; weight: Font.DemiBold } }
                        Repeater {
                            model: group.modelData.files
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property bool here: modelData.path === root.path
                                readonly property bool changed: here ? root.dirty : modelData.path in root.drafts
                                width: tree.width
                                height: 32
                                radius: 8
                                color: here ? Theme.withAlpha(Theme.primary, 0.18) : press.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.07) : "transparent"
                                Icon {
                                    id: sign
                                    x: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: 18
                                    color: Theme.surfaceVariantText
                                    name: row.modelData.link ? "lock" : group.modelData.title === "Logic" ? "bolt" : /\.(glsl|frag)$/.test(row.modelData.path) ? "animation" : row.modelData.path.endsWith(".json") ? "data_object" : "description"
                                }
                                Label {
                                    anchors { left: sign.right; leftMargin: 8; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                                    text: root.called(row.modelData.path)
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.fontSizeSmall
                                    opacity: root.off(row.modelData.path) ? 0.45 : 1
                                }
                                Rectangle { visible: row.changed; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 7; height: 7; radius: 4; color: Theme.primary }
                                MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!row.here) root.open(row.modelData.path) }
                            }
                        }
                    }
                }
            }
        }
    }
    Rectangle { x: side.width + 12; width: 1; height: parent.height; color: Theme.outlineVariant }

    // === What is open ===
    Item {
        id: bench
        anchors { left: side.right; leftMargin: 26; right: parent.right; top: parent.top; bottom: parent.bottom }

        Label {
            visible: root.path === ""
            anchors.centerIn: parent
            width: Math.min(420, parent.width)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Theme.surfaceVariantText
            text: root.barred ? "This theme comes with code of somebody else that may not run. Allow it first, to change it here." : "Open a file, or make something with New. Logic is what widgets do when something happens: put it together from blocks, or write it."
        }

        Item {
            id: top_
            visible: root.path !== ""
            width: parent.width
            height: 40
            Label {
                anchors { left: parent.left; right: ways.visible ? ways.left : parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: root.path + (root.dirty ? " •" : "")
                elide: Text.ElideMiddle
                font.family: Theme.monoFontFamily
                color: Theme.surfaceVariantText
            }
            DButtonGroup {
                id: ways
                visible: root.logical
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                size: "small"
                model: ["Blocks", "Code"]
                currentIndex: root.coding ? 1 : 0
                onSelectionChanged: (index, selected) => {
                    if (!selected)
                        return;
                    if (index === 0)
                        root.blocks = Blocks.read(code.text);
                    root.coding = index === 1;
                }
            }
        }
        BlockView {
            id: visual
            visible: root.path !== "" && root.logical && !root.coding && root.blocks !== null
            anchors { left: parent.left; right: parent.right; top: top_.bottom; topMargin: 10; bottom: below.top; bottomMargin: 10 }
            it: root.blocks ?? Blocks.blank("")
            themes: root.daemon.themes
            widgets: SettingsData.desktopWidgetInstances.filter(i => i.widgetType === "ownCard" && i.config?.widget).map(i => i.config.widget)
            onChanged: it => {
                root.blocks = it;
                code.text = Blocks.write(it, root.shared, Blocks.isOff(code.text));
            }
        }
        Column {
            visible: root.path !== "" && root.logical && !root.coding && root.blocks === null
            anchors.centerIn: visual
            width: Math.min(420, parent.width)
            spacing: 12
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone; color: Theme.surfaceVariantText; text: "This was written by hand, so it has no blocks. It stays as it is in Code." }
            DButton { anchors.horizontalCenter: parent.horizontalCenter; visible: !root.fixed; text: "Begin again with blocks"; variant: "tonal"; onClicked: visual.changed(Blocks.blank("")) }
        }
        CodeArea {
            id: code
            visible: root.path !== "" && (!root.logical || root.coding)
            anchors.fill: visual
            readOnly: root.barred
            language: ({ qml: "QML", js: "JavaScript", json: "JSON", py: "Python", glsl: "GLSL", frag: "GLSL" })[root.path.split(".").pop()] ?? "QML"
            wrong: Number(/^Line (\d+)/.exec(root.problem)?.[1] ?? 0)
            onEdited: if (root.path) root.news = ""
            onSave: root.save()
        }

        Column {
            id: below
            visible: root.path !== ""
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 8
            // Mistakes, each with its line
            Repeater {
                model: root.problem ? root.problem.split("\n").slice(0, 4) : []
                Rectangle {
                    id: mistake
                    required property string modelData
                    width: below.width
                    height: words.height + 12
                    radius: 8
                    color: Theme.withAlpha(Theme.error, 0.14)
                    Icon { x: 8; y: 6; name: "error"; size: 18; color: Theme.error }
                    Label { id: words; x: 34; y: 6; width: parent.width - 44; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fontSizeSmall; text: mistake.modelData }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.coding = true;
                            code.show(Number(/^Line (\d+)/.exec(mistake.modelData)?.[1] ?? 1));
                        }
                    }
                }
            }
            Label {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                text: root.lacking || root.news || (root.barred ? "" : root.file?.link ? "This one came with the dotfiles, so you change a copy." : "")
            }
            Flow {
                width: parent.width
                spacing: 8
                DButton { enabled: !root.barred && (root.fixed || root.dirty); text: root.file?.link ? "Make a copy" : "Save"; iconName: root.file?.link ? "content_copy" : "save"; onClicked: root.save() }
                DButton {
                    visible: root.logical && root.file !== null
                    enabled: !root.dirty && !root.off(root.path) && !root.barred
                    text: "Try it"
                    iconName: "play_arrow"
                    variant: "tonal"
                    onClicked: Themes.tried(root.base + root.path)
                }
                DButton {
                    visible: root.logical && !root.fixed
                    text: Blocks.isOff(code.text) ? "Switch on" : "Switch off"
                    variant: "tonal"
                    onClicked: {
                        code.text = Blocks.turned(code.text, !Blocks.isOff(code.text));
                        root.save();
                    }
                }
                DButton { visible: /^widgets\/[^/]+\.qml$/.test(root.path) && root.file !== null; text: "Put it on the desktop"; iconName: "add"; variant: "tonal"; onClicked: root.place(root.called(root.path)) }
                DButton { visible: !root.direct && root.news !== ""; text: "Start Dux again"; iconName: "restart_alt"; variant: "tonal"; onClicked: Quickshell.execDetached(["systemctl", "--user", "restart", "dms"]) }
                DButton { visible: root.dirty && root.file !== null; text: "Undo"; variant: "text"; onClicked: { code.text = root.text; root.keep(); root.open(root.path); } }
                DButton {
                    visible: !root.fixed && !/^(theme|scene)\.json$/.test(root.path)
                    text: root.sure ? "Delete for good" : "Delete"
                    iconName: "delete"
                    variant: "text"
                    onClicked: root.sure ? root.remove() : root.sure = true
                }
            }
        }
    }
}
