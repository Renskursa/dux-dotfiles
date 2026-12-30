import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import "../../../widgets-shared"
import "Servers.js" as Servers

// In the card's settings: its servers, to add, change, order, hide and remove.
Column {
    id: root

    property var items: []
    property var games: ({})
    property int open: -1 // which one is being changed
    readonly property var settings: {
        let above = parent;
        while (above && !("pluginId" in above && "saveValue" in above))
            above = above.parent;
        return above;
    }
    // Any other game is the last to choose.
    readonly property var kinds: Object.keys(games).sort((a, b) => (a === "other") - (b === "other") || games[a].title.localeCompare(games[b].title))

    width: parent?.width ?? 0
    spacing: Theme.spacingS

    onSettingsChanged: loadValue()
    function loadValue(): void {
        items = Servers.read(settings?.loadValue("servers", []));
    }
    function save(list: var): void {
        items = list;
        settings?.saveValue("servers", list);
    }
    function change(index: int, key: string, value: var): void {
        if ((items[index]?.[key] ?? "") !== value)
            save(items.map((s, i) => i === index ? Object.assign({}, s, { [key]: value }) : s));
    }
    function move(index: int, to: int): void {
        const list = items.slice();
        list.splice(to, 0, list.splice(index, 1)[0]);
        open = -1;
        save(list);
    }
    function remove(index: int): void {
        open = -1;
        save(items.filter((s, i) => i !== index));
    }
    function add(): void {
        save(items.concat([{ name: "New server", game: "minecraft", address: "", login: "" }]));
        open = items.length - 1;
    }

    Process {
        running: true
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/serversCard/servers.py", "--games"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.games = JSON.parse(text);
                } catch (e) {}
            }
        }
    }

    component Field: Column {
        id: field
        required property int at
        required property string key
        property alias labelText: box.labelText
        property alias placeholderText: box.placeholderText
        property alias isError: box.isError
        readonly property alias text: box.text
        property string help: ""
        readonly property string saved: root.items[at]?.[key] ?? ""
        width: parent?.width ?? 0
        spacing: 2
        onSavedChanged: if (!box.activeFocus) box.text = saved
        Component.onCompleted: box.text = saved

        DTextField {
            id: box
            width: parent.width
            onEditingFinished: root.change(field.at, field.key, text.trim())
            onActiveFocusChanged: if (!activeFocus) root.change(field.at, field.key, text.trim())
        }
        Label {
            width: parent.width
            leftPadding: Theme.spacingM
            visible: text !== ""
            wrapMode: Text.Wrap
            text: field.help
            color: field.isError ? Theme.error : Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    Label { text: "Servers"; font.weight: Font.Medium }

    Repeater {
        model: root.items.length

        Rectangle {
            id: row
            required property int index
            readonly property var server: root.items[index] ?? {}
            readonly property var game: root.games[server.game] ?? root.games.other ?? {}
            readonly property bool opened: root.open === index
            width: root.width
            height: inside.height
            radius: Theme.cornerRadius
            color: Theme.chipSurface

            Column {
                id: inside
                width: parent.width
                bottomPadding: row.opened ? Theme.spacingM : 0

                Item {
                    width: parent.width
                    height: 52

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open = row.opened ? -1 : row.index
                    }
                    Icon {
                        id: mark
                        anchors { left: parent.left; leftMargin: Theme.spacingM; verticalCenter: parent.verticalCenter }
                        name: row.server.icon || row.game.icon || "stadia_controller"
                        color: Theme.primary
                        opacity: row.server.hidden ? 0.4 : 1
                    }
                    Column {
                        anchors { left: mark.right; leftMargin: Theme.spacingM; right: buttons.left; verticalCenter: parent.verticalCenter }
                        opacity: row.server.hidden ? 0.5 : 1
                        Label { width: parent.width; elide: Text.ElideRight; text: row.server.name ?? "" }
                        Label {
                            width: parent.width
                            elide: Text.ElideRight
                            text: row.server.address || "Write its address"
                            color: row.server.address ? Theme.surfaceVariantText : Theme.error
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                    Row {
                        id: buttons
                        anchors { right: parent.right; rightMargin: Theme.spacingS; verticalCenter: parent.verticalCenter }
                        DActionButton {
                            iconName: "keyboard_arrow_up"
                            tooltipText: "Further up"
                            enabled: row.index > 0
                            opacity: enabled ? 1 : 0.3
                            onClicked: root.move(row.index, row.index - 1)
                        }
                        DActionButton {
                            iconName: "keyboard_arrow_down"
                            tooltipText: "Further down"
                            enabled: row.index < root.items.length - 1
                            opacity: enabled ? 1 : 0.3
                            onClicked: root.move(row.index, row.index + 1)
                        }
                        DActionButton {
                            iconName: row.server.hidden ? "visibility_off" : "visibility"
                            tooltipText: row.server.hidden ? "Show it" : "Hide it"
                            onClicked: root.change(row.index, "hidden", !row.server.hidden)
                        }
                        DActionButton {
                            iconName: row.opened ? "expand_less" : "edit"
                            tooltipText: row.opened ? "Done" : "Change it"
                            onClicked: root.open = row.opened ? -1 : row.index
                        }
                        DActionButton {
                            iconName: "delete"
                            tooltipText: "Remove it"
                            onClicked: root.remove(row.index)
                        }
                    }
                }

                Loader {
                    x: Theme.spacingM
                    width: parent.width - 2 * x
                    active: row.opened
                    visible: active
                    sourceComponent: Column {
                        spacing: Theme.spacingS

                        DDropdown {
                            width: parent.width
                            text: "Game"
                            options: root.kinds.map(kind => root.games[kind].title)
                            optionIcons: root.kinds.map(kind => root.games[kind].icon)
                            currentValue: row.game.title ?? ""
                            onValueChanged: value => root.change(row.index, "game", root.kinds.find(kind => root.games[kind].title === value) ?? "other")
                        }
                        Field { at: row.index; key: "name"; labelText: "Name" }
                        Field {
                            at: row.index
                            key: "address"
                            labelText: "Address"
                            placeholderText: "my-server" + (row.game.port ? "" : ":1234")
                            help: row.game.port ? `Port ${row.game.port}, unless you write another one after a colon` : "With its port after a colon"
                            isError: text !== "" && !/^[A-Za-z0-9][A-Za-z0-9.-]*(:\d{1,5})?$/.test(text.trim())
                        }
                        Field {
                            at: row.index
                            key: "login"
                            labelText: row.game.ask === "login" ? "SSH login" : "SSH login (optional)"
                            placeholderText: "me@my-server"
                            help: row.game.ask === "login" ? "This game only tells through its log whether it is up. Needs an SSH key, and the server in Docker" : "To read from its log who is playing. Needs an SSH key, and the server in Docker"
                            isError: text !== "" && !/^\w[\w.-]*@[A-Za-z0-9][A-Za-z0-9.-]*$/.test(text.trim())
                        }
                        Field { at: row.index; key: "icon"; labelText: "Symbol (optional)"; placeholderText: row.game.icon ?? ""; help: "A name from fonts.google.com/icons" }
                        Field { at: row.index; key: "link"; labelText: "Link (optional)"; placeholderText: "https://..."; help: "What a click opens, if you choose that below" }
                    }
                }
            }
        }
    }

    DButton {
        text: "Add a server"
        iconName: "add"
        onClicked: root.add()
    }
    Label {
        width: parent.width
        wrapMode: Text.Wrap
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        text: "For another game, put a file in ~/.config/dms/servers. The ones in ~/.config/dms/plugins/ownCard/serversCard/games show how."
    }
}
