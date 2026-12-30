pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import "../widgets-shared"
import "../plugins/ownCard/serversCard"
import "../plugins/ownCard/serversCard/Servers.js" as Servers

// Game servers: up or down, and who is on. Which ones, and what else it shows, is in its settings.
// widget: serversCard
CardBase {
    id: root

    property real defaultWidth: 240
    property real defaultHeight: 190
    minWidth: 180
    minHeight: 60

    // Its settings
    readonly property string wanted: JSON.stringify(Servers.read(pluginData.servers).filter(s => s.address && !s.hidden))
    readonly property string under: pluginData.under ?? "players"
    readonly property string click: pluginData.click ?? "copy"
    readonly property bool clicks: click !== "nothing"
    readonly property bool titled: pluginData.showTitle ?? true
    readonly property bool empty: wanted === "[]"
    onWantedChanged: refresh()

    // What it knows, also for looks of your own. null until they have answered.
    property var answers: null
    readonly property var servers: {
        const there = answers?.filter(s => s.up || !(pluginData.hideDown ?? false)) ?? null;
        return pluginData.order === "busy" ? there?.sort((a, b) => b.online - a.online || (b.up === true) - (a.up === true)) ?? null : there;
    }
    readonly property var hosts: [...new Set((servers ?? []).map(s => s.address.split(":")[0]))]
    readonly property int disk: pluginData.showDisk ?? true ? Math.max(0, ...(answers ?? []).map(s => s.disk ?? 0)) : 0
    readonly property string title: pluginData.title || (hosts.length === 1 ? hosts[0].split(".")[0] : "Servers")
    readonly property string hint: empty ? "Right click the desktop, edit the widgets and add your servers in this one's settings." : servers?.length === 0 ? "None of them is up" : ""
    property string copied: ""

    // The line under a server's name
    function status(server: var, hovered: bool): string {
        if (copied === server.name)
            return "Address copied";
        if (under === "nothing")
            return "";
        if (hovered || under === "address")
            return server.address;
        if (!server.up)
            return server.up === null ? "Not reachable" : "Down";
        if (server.online === 0)
            return "Nobody on";
        return server.names.length > 0 ? server.names.join(", ") : server.online + " playing";
    }
    function press(server: var): void {
        if (click === "open" && server.link)
            Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "xdg-open", server.link]);
        else if (clicks)
            copy(server);
    }
    function copy(server: var): void {
        Quickshell.execDetached(["wl-copy", "--", server.address]);
        copied = server.name;
        copiedTimer.restart();
    }
    function refresh(): void {
        if (empty)
            answers = null;
        else if (ask.running)
            ask.again = ask.asked !== wanted;
        else
            ask.running = true;
    }

    Process {
        id: ask
        property string asked: ""
        property bool again: false // the settings changed meanwhile
        onStarted: asked = root.wanted
        onExited: {
            if (again)
                Qt.callLater(root.refresh);
            again = false;
        }
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/serversCard/servers.py", root.wanted]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.answers = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 1000 * Math.max(10, Number(root.pluginData.every ?? 90))
        repeat: true
        triggeredOnStart: true
        running: !root.unseen
        onTriggered: root.refresh()
    }
    Timer {
        id: copiedTimer
        interval: 1800
        onTriggered: root.copied = ""
    }

    CardTitle {
        id: title
        width: parent.width
        height: root.titled ? implicitHeight : 0
        visible: root.titled
        icon: root.pluginData.icon || "dns"
        text: root.title
        color: root.glass.accent
        note: root.servers?.length && !root.servers.some(s => s.up) ? "offline" : root.disk >= 90 ? "disk " + root.disk + "% full" : ""
    }

    Label {
        anchors { top: rows.top; left: parent.left; right: parent.right }
        visible: text !== ""
        text: root.hint
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
    }

    Column {
        id: rows
        // Lower rows for many servers, and only as many as there is room for.
        readonly property real room: root.height - 2 * root.padding - y
        readonly property int count: Math.min(root.servers?.length ?? 0, Math.max(1, Math.floor((room + spacing) / (22 + spacing))))
        readonly property real each: Math.min(54, (room + spacing) / Math.max(1, count) - spacing)
        anchors { top: title.bottom; topMargin: root.titled ? Theme.spacingS : 0; left: parent.left; right: parent.right }
        spacing: 2

        Repeater {
            model: (root.servers ?? []).slice(0, rows.count)
            ServerRow {
                required property var modelData
                card: root
                server: modelData
                width: rows.width
                height: rows.each
            }
        }
    }
}
