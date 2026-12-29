pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import "../widgets-shared"

// Game servers: up or down, and who is on. A click copies the address.
// widget: serversCard
CardBase {
    id: root

    property real defaultWidth: 240
    property real defaultHeight: 190
    minWidth: 180
    minHeight: 110

    readonly property string wanted: pluginData.servers ?? ""
    onWantedChanged: ask.running = true
    property var servers: null
    readonly property var hosts: [...new Set((servers ?? []).map(s => s.address.split(":")[0]))]
    readonly property int disk: Math.max(0, ...(servers ?? []).map(s => s.disk ?? 0))
    property string copied: ""
    function copy(server: var): void {
        Quickshell.execDetached(["wl-copy", "--", server.address]);
        copied = server.name;
        copiedTimer.restart();
    }

    Process {
        id: ask
        command: ["python3", "-I", Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/serversCard/servers.py", root.wanted]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.servers = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 90000
        repeat: true
        triggeredOnStart: true
        running: !root.unseen
        onTriggered: ask.running = true
    }
    Timer {
        id: copiedTimer
        interval: 1800
        onTriggered: root.copied = ""
    }

    CardTitle {
        id: title
        width: parent.width
        icon: "dns"
        text: root.hosts.length === 1 ? root.hosts[0].split(".")[0] : "Servers"
        color: root.glass.accent
        note: root.servers?.length && !root.servers.some(s => s.up) ? "offline" : root.disk >= 90 ? "disk " + root.disk + "% full" : ""
    }

    Label {
        anchors { top: title.bottom; topMargin: Theme.spacingS; left: parent.left; right: parent.right }
        visible: root.wanted === ""
        text: "Right click the desktop, edit the widgets and write your servers in this one's settings."
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
    }

    Column {
        id: rows
        // Lower rows for many servers, and only as many as there is room for.
        readonly property real room: root.height - 2 * root.padding - title.height - Theme.spacingS
        readonly property int count: Math.min(root.servers?.length ?? 0, Math.max(1, Math.floor((room + spacing) / (22 + spacing))))
        readonly property real each: Math.min(54, (room + spacing) / Math.max(1, count) - spacing)
        anchors { top: title.bottom; topMargin: Theme.spacingS; left: parent.left; right: parent.right }
        spacing: 2

        Repeater {
            model: (root.servers ?? []).slice(0, rows.count)

            Rectangle {
                id: row
                required property var modelData
                readonly property bool up: modelData.up === true
                width: parent.width
                height: rows.each
                readonly property bool roomy: height >= 42 // for a second line
                radius: Theme.cornerRadiusM
                color: area.containsMouse ? Theme.surfaceHover : "transparent"

                Rectangle {
                    id: badge
                    width: Math.min(34, row.height - 2)
                    height: width
                    radius: width / 2
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.modelData.online > 0 ? root.glass.accent : Theme.withAlpha(root.glass.accent, row.up ? 0.18 : 0.08)
                    Icon {
                        anchors.centerIn: parent
                        name: row.modelData.icon
                        size: Math.round(badge.width * 0.59)
                        color: row.modelData.online > 0 ? root.glass.readableOn(root.glass.accent) : Theme.withAlpha(root.glass.accent, row.up ? 1 : 0.5)
                    }
                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom }
                        width: Math.round(badge.width * 0.3)
                        height: width
                        radius: width / 2
                        color: row.up ? Theme.success : row.modelData.up === false ? Theme.error : Theme.surfaceTextMedium
                    }
                }
                Label {
                    id: name
                    anchors { left: badge.right; leftMargin: Theme.spacingS; right: parent.right; top: parent.top; topMargin: row.roomy ? (row.height - 36) / 2 : (row.height - height) / 2 }
                    text: row.modelData.name
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Label {
                    anchors { left: name.left; right: parent.right; rightMargin: 4; top: name.bottom }
                    visible: row.roomy
                    textFormat: Text.PlainText
                    text: {
                        const s = row.modelData;
                        if (root.copied === s.name)
                            return "Address copied";
                        if (area.containsMouse)
                            return s.address;
                        if (s.up === null)
                            return "Not reachable";
                        if (!s.up)
                            return "Down";
                        if (s.online === 0)
                            return "Nobody on";
                        return s.names.length > 0 ? s.names.join(", ") : s.online + " playing";
                    }
                    color: row.modelData.online > 0 ? root.glass.accent : Theme.surfaceTextMedium
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.copy(row.modelData)
                }
            }
        }
    }
}
