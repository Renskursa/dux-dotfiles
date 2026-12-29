import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "tools/Files.js" as Files
import "samples.js" as Samples

// Draw something with code of your own: pick what is saved or start a new one, change it, save it under a name. For a clock, for
// what is in the air of a wallpaper, for a card or a widget of your own. What came with the dotfiles is a link and stays as it is; what
// a theme brings is changed in the theme.
Column {
    id: root

    property string kind: card ? "card" : "clock" // "wallpaper" or "widget"
    property string card: ""      // the plugin's id
    property string chosen: ""    // the name of the one in use
    property string theme: ""     // that a widget came with
    property bool editing: true   // or only picking
    property string label: kind === "widget" ? "Widget" : "Your own code"
    property real room: 340       // how high the code may be
    signal picked(string name)

    readonly property string folder: Quickshell.env("HOME") + "/.config/dms/" + { clock: "clocks", wallpaper: "wallpapers", card: "looks", widget: "widgets" }[kind]
    // What a new one can start from
    readonly property var samples: kind === "widget" ? Samples.widgets : { New: kind === "card" ? Samples.card(card) : Samples[kind] }
    property string sample: Object.keys(samples)[0]
    readonly property string none: "None"
    property var saved: []   // names
    property var shipped: [] // those that are links
    property string name: ""
    property string problem: ""
    property bool done: false
    property bool saving: false
    property bool sure: false // that it may be deleted

    // A look is a folder, with a file for each card that it draws.
    function file_(which: string): string {
        return kind === "clock" ? Themes.clock(which) : kind === "card" ? Themes.look(which, card) : kind === "widget" ? Themes.widget(theme, which) : `${folder}/${which}.qml`;
    }

    width: parent?.width ?? 0
    spacing: Theme.spacingS

    // What is being typed stays.
    onChosenChanged: if (chosen !== name) open(chosen)
    Component.onCompleted: {
        list.running = true;
        open(chosen);
    }
    function open(which: string): void {
        name = which;
        title.text = which || (kind === "widget" ? sample.replace("New: ", "") : "My " + (card ? "look" : kind));
        problem = "";
        done = sure = false;
        editor.text = which ? "" : samples[sample];
        file.path = which ? file_(which) : "";
    }
    function save(): void {
        const wished = title.text.replace(/[^\p{L}\p{N} _-]/gu, "").trim() || "My code";
        let free = wished;
        for (let i = 2; shipped.includes(free) || free !== name && saved.includes(free); i++)
            free = `${wished} ${i}`;
        // A look has other files that it needs, so all of it is copied.
        folders.command = ["sh", "-c", '[ -z "$3" ] || [ -e "$2" ] || cp -rL "$1" "$2"; mkdir -p "$(dirname "$4")"', "sh", name && file_(name).replace(/\/[^\/]*$/, ""), `${folder}/${free}`, card && name && free !== name ? "copy" : "", file_(free)];
        folders.name = free;
        saving = true;
        folders.running = true;
    }
    Process {
        id: folders
        property string name: ""
        onExited: {
            file.path = root.file_(name);
            file.setText(editor.text);
        }
    }
    function check(): void {
        saving = false;
        name = title.text = folders.name;
        trial.draw(editor.text, file.path);
        problem = trial.problem;
        Themes.changed(file.path);
        trial.draw("", "");
        done = problem === "";
        root.picked(name);
        list.running = true;
    }

    // To find mistakes.
    Code {
        id: trial
        visible: false
        scene: Scene.of(Scene.largest)
    }
    FileView {
        id: file
        printErrors: false
        atomicWrites: true
        onLoaded: if (!root.saving) editor.text = text()
        onLoadFailed: if (path && !root.saving) editor.text = root.samples[root.sample]
        onSaved: root.check()
    }
    Process {
        id: list
        command: ["sh", "-c", 'mkdir -p "$0"; cd "$0" && if [ -n "$1" ]; then find . -mindepth 2 -maxdepth 2 -name "$1.qml" -printf "%y%h\\n"; else find . -maxdepth 1 -name "*.qml" -printf "%y%p\\n"; fi | sort -k1.2', root.folder, root.card]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.split("\n").filter(Boolean).map(l => ({ link: l[0] === "l", name: l.slice(3).replace(/\.qml$/, "") }));
                const themes = root.kind === "clock" ? Themes.having("look", "clock") : root.card ? Themes.having("look", root.card) : root.theme ? Themes.all[root.theme]?.widgets ?? [] : [];
                root.saved = [...found.map(f => f.name), ...themes];
                root.shipped = [...found.filter(f => f.link).map(f => f.name), ...themes.filter(t => Themes.all[root.theme || t]?.shipped)];
            }
        }
    }
    Process {
        id: remover
        onExited: {
            list.running = true;
            root.open("");
            root.picked("");
        }
    }

    Binding { // which stays when the dropdown sets it itself
        target: which
        property: "currentValue"
        value: root.editing ? root.name || root.sample : root.chosen || root.none
    }
    DDropdown {
        id: which
        width: parent.width
        text: root.label
        description: root.editing ? (file.path.startsWith(Themes.folder) ? file.path.replace(/\/[^\/]*$/, "") : root.folder).replace(Quickshell.env("HOME"), "~") : "Write or change it with Super+F10, C"
        options: root.kind !== "widget" ? [root.none, ...root.saved, ...(root.editing ? Object.keys(root.samples) : [])] : [...(root.editing ? Object.keys(root.samples) : []), ...root.saved]
        onValueChanged: value => {
            const fresh = !root.saved.includes(value) && value in root.samples;
            if (fresh)
                root.sample = value;
            root.open(fresh || value === root.none ? "" : value);
            if (!fresh)
                root.picked(root.name);
        }
    }

    Rectangle {
        visible: root.editing
        width: parent.width
        height: root.room
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest

        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.margins: Theme.spacingM
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: Math.max(width, editor.implicitWidth)
            contentHeight: Math.max(height, editor.implicitHeight)

            TextEdit {
                id: editor
                width: scroll.contentWidth
                height: scroll.contentHeight
                color: Theme.surfaceText
                selectionColor: Theme.primary
                selectedTextColor: Theme.onPrimary
                selectByMouse: true
                activeFocusOnTab: true
                textFormat: TextEdit.PlainText
                font { family: Theme.monoFontFamily; pixelSize: Theme.fontSizeSmall }
                onTextChanged: root.done = false
                onCursorRectangleChanged: {
                    const c = cursorRectangle;
                    if (!activeFocus)
                        return;
                    scroll.contentX = Math.max(Math.min(scroll.contentX, c.x), c.x + 12 - scroll.width);
                    scroll.contentY = Math.max(Math.min(scroll.contentY, c.y), c.y + c.height - scroll.height);
                }
                Keys.onTabPressed: insert(cursorPosition, "    ")
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_S && event.modifiers & Qt.ControlModifier) {
                        root.save();
                        event.accepted = true;
                    }
                }
            }
        }
    }

    StyledText {
        width: parent.width
        visible: root.editing && text !== ""
        text: root.problem || (root.done ? "Saved, and on your desktop." : root.shipped.includes(title.text) ? "This one came with the dotfiles, so your changes are saved as a copy." : "")
        color: root.problem ? Theme.error : Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
    }

    Row {
        visible: root.editing
        width: parent.width
        spacing: Theme.spacingS
        DTextField {
            id: title
            width: parent.width - buttons.width - parent.spacing
            placeholderText: "Name"
            maximumLength: 40
        }
        Row {
            id: buttons
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS
            DButton { text: "Save"; iconName: "save"; onClicked: root.save() }
            DButton {
                visible: root.name !== "" && root.saved.includes(root.name) && !root.shipped.includes(root.name) && !file.path.startsWith(Themes.folder)
                text: root.sure ? "Delete for good" : "Delete"
                iconName: "delete"
                variant: "tonal"
                onClicked: {
                    if (!root.sure)
                        return root.sure = true;
                    remover.command = ["rm", "--", root.file_(root.name)];
                    remover.running = true;
                }
            }
        }
    }
}
