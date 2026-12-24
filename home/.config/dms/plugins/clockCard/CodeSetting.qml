import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "../../widgets-shared/tools/Files.js" as Files

// Write a clock yourself: pick a saved one or start a new one, change its code, save it under a name.
// They are files in ~/.config/dms/clocks. Those that come with the dotfiles are links and stay as they are.
Column {
    id: root

    required property var settings
    readonly property string folder: Quickshell.env("HOME") + "/.config/dms/clocks"
    readonly property string fresh: "New clock"
    property var saved: []   // names
    property var shipped: [] // those that are links
    property string name: ""
    property string seen: ""
    property string problem: ""
    property bool done: false

    readonly property string sample: `import QtQuick
import qs.Common

// clock.hours, .minutes, .day, .below (date and weather), .date
// clock.accent, .text (colours that suit the wallpaper)
// clock.subject: where whoever is in the wallpaper stands, or null
// More in the clocks that came with the dotfiles.
Item {
    property var clock: parent.clock

    Text {
        anchors.centerIn: parent
        text: clock.hours + ":" + clock.minutes
        color: clock.accent
        font { family: Theme.fontFamily; pixelSize: parent.height * 0.6; weight: 800 }
    }
}
`

    width: parent?.width ?? 0
    spacing: Theme.spacingS

    function loadValue(): void {
        // Dux calls this after every change; what is being typed stays.
        const now = settings.loadValue("code", "");
        if (now === seen && editor.text)
            return;
        seen = now;
        if (now !== name || !editor.text)
            open(now);
    }
    function open(which: string): void {
        name = which;
        title.text = which || "My clock";
        problem = "";
        done = false;
        editor.text = which ? "" : sample;
        file.path = which ? `${folder}/${which}.qml` : "";
    }
    function save(): void {
        const wished = title.text.replace(/[^\p{L}\p{N} _-]/gu, "").trim() || "My clock";
        let free = wished;
        for (let i = 2; shipped.includes(free); i++)
            free = `${wished} ${i}`;
        file.path = `${folder}/${free}.qml`;
        file.setText(editor.text);
        name = title.text = free;
        problem = "";
        try {
            Qt.createQmlObject(editor.text, trial, Files.url(file.path)).destroy();
        } catch (e) {
            problem = e.qmlErrors?.map(p => `Line ${p.lineNumber}: ${p.message}`).join("\n") ?? String(e);
        }
        done = problem === "";
        settings.saveValue("code", free);
        list.running = true;
    }

    Component.onCompleted: list.running = true
    onVisibleChanged: if (visible) loadValue()

    // To find mistakes.
    Item {
        id: trial
        visible: false
        property bool front: false
        property var clock: ({ hours: "12", minutes: "34", day: "TUESDAY", below: "", date: new Date(), time: 0, accent: Theme.primary, light: Theme.surface, text: Theme.surfaceText, subject: null, scene: null, origin: Qt.point(0, 0) })
    }

    FileView {
        id: file
        printErrors: false
        atomicWrites: true
        onLoaded: editor.text = text()
        onLoadFailed: editor.text = root.sample
    }
    Process {
        id: list
        command: ["sh", "-c", 'mkdir -p "$0" && find "$0" -name "*.qml" -printf "%y%f\\n" | sort -k1.2', root.folder]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.split("\n").filter(Boolean).map(l => ({ link: l[0] === "l", name: l.slice(1, -4) }));
                root.saved = found.map(f => f.name);
                root.shipped = found.filter(f => f.link).map(f => f.name);
            }
        }
    }
    Process {
        id: remover
        onExited: list.running = true
    }

    DDropdown {
        width: parent.width
        text: "Saved clock"
        description: "In ~/.config/dms/clocks"
        currentValue: root.name || root.fresh
        options: root.saved.concat(root.fresh)
        onValueChanged: value => {
            root.open(value === root.fresh ? "" : value);
            if (value !== root.fresh)
                root.settings.saveValue("code", value);
        }
    }

    Rectangle {
        width: parent.width
        height: 340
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
        visible: text !== ""
        text: root.problem || (root.done ? "Saved, and on your desktop." : root.shipped.includes(title.text) ? "This one came with the dotfiles, so your changes are saved as a copy." : "")
        color: root.problem ? Theme.error : Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
    }

    Row {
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
                visible: root.name !== "" && root.saved.includes(root.name) && !root.shipped.includes(root.name)
                text: "Delete"
                iconName: "delete"
                variant: "tonal"
                onClicked: {
                    remover.command = ["rm", "--", `${root.folder}/${root.name}.qml`];
                    remover.running = true;
                    root.open("");
                    root.settings.saveValue("code", "");
                }
            }
        }
    }
}
