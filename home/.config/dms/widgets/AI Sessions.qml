pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import "../widgets-shared"
import "../plugins/ownCard/aiCard"

// What the AI tools chosen in the settings are doing. sessions.py knows where each of them keeps that.
// widget: aiCard
CardBase {
    id: root

    property real defaultWidth: 330
    property real defaultHeight: 190
    minWidth: 220
    minHeight: 100

    readonly property string pluginFolder: Quickshell.env("HOME") + "/.config/dms/plugins/ownCard/aiCard"
    readonly property var tools: Tools.all.filter(t => pluginData[t.key] ?? t.on)
    property var states: ({})
    property real now: Date.now()

    // Sessions that asked something long ago would otherwise sit on the desktop for good.
    readonly property var list: {
        const rows = Object.values(states).filter(s => s.kind !== "done" || now - s.at < 2 * 3600e3);
        const order = { needs: 0, limit: 1, working: 2, loaded: 3, failed: 4, done: 5 };
        return rows.filter(s => now - s.at < 3 * 86400e3 || s.kind === "working" || s.kind === "loaded").sort((a, b) => order[a.kind] - order[b.kind] || b.at - a.at);
    }
    readonly property int older: Object.values(states).filter(s => (s.kind === "needs" || s.kind === "limit") && now - s.at >= 3 * 86400e3).length
    readonly property int working: list.filter(s => s.kind === "working").length
    readonly property int needing: list.filter(s => s.kind === "needs").length

    function ago(at: real): string {
        const minutes = Math.floor((now - at) / 60000);
        return minutes < 1 ? "now" : minutes < 60 ? minutes + " min" : minutes < 1440 ? Math.floor(minutes / 60) + " h" : Math.floor(minutes / 1440) + " d";
    }

    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: root.now = Date.now()
    }

    Process {
        command: ["python3", "-I", root.pluginFolder + "/sessions.py", root.tools.map(t => t.key).join(",")]
        running: root.tools.length > 0 && !root.unseen
        onCommandChanged: {
            root.states = {};
            running = false;
            running = Qt.binding(() => root.tools.length > 0 && !root.unseen);
        }
        stdout: SplitParser {
            onRead: line => {
                const next = {};
                for (const s of JSON.parse(line))
                    next[s.id] = s;
                root.now = Date.now();
                root.states = next;
            }
        }
    }

    CardTitle {
        id: title
        width: parent.width
        icon: "smart_toy"
        text: "AI"
        color: root.glass.accent
        note: root.needing > 0 ? (root.needing === 1 ? "1 needs you" : root.needing + " need you") : root.working > 0 ? root.working + " working" : ""
    }

    Column {
        id: rows
        anchors { top: title.bottom; topMargin: Theme.spacingS; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true

        readonly property int fits: Math.max(1, Math.floor(height / 44))

        Repeater {
            model: ScriptModel {
                values: root.list.slice(0, rows.fits).map(s => s.id)
            }

            Rectangle {
                id: row
                required property string modelData
                readonly property var session: root.states[modelData] ?? { name: "", tool: "", text: "", kind: "done", at: 0, folder: "" }
                readonly property bool calls: session.kind === "needs"

                width: rows.width
                height: 44
                radius: Theme.cornerRadiusM
                color: area.containsMouse ? Theme.surfaceHover : "transparent"

                Rectangle {
                    id: badge
                    width: 28
                    height: 28
                    radius: 14
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.calls ? root.glass.accent : Theme.withAlpha(root.glass.accent, 0.18)

                    Icon {
                        id: sign
                        anchors.centerIn: parent
                        name: ({ needs: "question_mark", limit: "hourglass_top", working: "progress_activity", loaded: "memory", failed: "error", done: "check" })[row.session.kind]
                        size: 17
                        turning: row.session.kind === "working"
                        color: row.calls ? root.glass.readableOn(root.glass.accent) : root.glass.accent

                        RotationAnimator {
                            target: sign
                            running: row.session.kind === "working" && !root.still && !Theme.reduceMotion
                            from: 0
                            to: 360
                            duration: 1400
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) sign.rotation = 0
                        }
                    }
                }

                Label {
                    id: name
                    anchors { left: badge.right; leftMargin: Theme.spacingS; right: when.left; rightMargin: Theme.spacingS; top: parent.top; topMargin: 4 }
                    text: row.session.name
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Label {
                    id: when
                    anchors { right: parent.right; rightMargin: 4; baseline: name.baseline }
                    text: (root.tools.length > 1 ? (root.tools.find(t => t.key === row.session.tool)?.name ?? "") + " · " : "") + root.ago(row.session.at)
                    color: Theme.surfaceTextMedium
                    font.pixelSize: Theme.fontSizeSmall
                }
                Label {
                    anchors { left: name.left; right: parent.right; rightMargin: 4; top: name.bottom }
                    text: row.session.text
                    textFormat: Text.PlainText
                    color: row.calls ? root.glass.accent : Theme.surfaceTextMedium
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "python3", "-I", root.pluginFolder + "/open.py", row.modelData, row.session.name, row.session.folder])
                }
            }
        }
    }

    Label {
        anchors.centerIn: rows
        width: rows.width
        visible: root.list.length === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.tools.length === 0 ? "Choose your AI tools in this card's settings" : root.older > 0 ? "Nothing running\n" + root.older + (root.older === 1 ? " older session still waits for you" : " older sessions still wait for you") : "Nothing running"
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeMedium
    }
    Label {
        anchors { bottom: parent.bottom; left: parent.left; leftMargin: 38 }
        visible: root.older > 0 && root.list.length > 0 && root.list.length < rows.fits
        text: "+ " + root.older + (root.older === 1 ? " older session waiting" : " older sessions waiting")
        color: Theme.surfaceTextMedium
        font.pixelSize: Theme.fontSizeSmall
    }
}
