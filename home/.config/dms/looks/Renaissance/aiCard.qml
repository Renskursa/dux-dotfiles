import QtQuick
import Quickshell
import qs.Common
import "../../widgets-shared"

// What the AI tools do, as the page of a book with a painted border.
// size: 330, 236
Item {
    id: root
    required property var card

    Fonts {}
    Item {
        width: 330
        height: 236
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)

        Piece { name: "leaf" }
        Words { id: title; x: 68; y: 13; height: 26; capitals: true; font { pixelSize: 18; weight: Font.Bold } color: "#8e2415"; text: "Scriptorium" }
        Words {
            anchors { left: title.right; leftMargin: 8; right: parent.right; rightMargin: 20 }
            y: 15
            height: 24
            horizontalAlignment: Text.AlignRight
            font { pixelSize: 14; italic: true }
            color: root.card.needing > 0 ? "#8e2415" : "#6b4a2a"
            text: root.card.needing > 0 ? (root.card.needing === 1 ? "1 needs you" : root.card.needing + " need you") : root.card.working > 0 ? root.card.working + " working" : ""
        }
        Rectangle { x: 68; y: 40; width: 242; height: 1; color: "#8e2415"; opacity: 0.4 }

        Column {
            x: 64
            y: 44
            width: 250
            Repeater {
                model: ScriptModel { values: root.card.list.slice(0, 4).map(s => s.id) }
                Rectangle {
                    id: row
                    required property string modelData
                    readonly property var session: root.card.states[modelData] ?? { name: "", tool: "", text: "", kind: "done", at: 0, folder: "" }
                    readonly property bool calls: session.kind === "needs"
                    width: 250
                    height: 44
                    radius: 3
                    color: area.containsMouse ? "#228e2415" : "transparent"

                    Piece { x: 1; y: 9; visible: row.calls; name: "bead" }
                    Icon {
                        id: sign
                        x: 4
                        y: 12
                        visible: !row.calls
                        name: ({ limit: "hourglass_top", working: "progress_activity", loaded: "memory", failed: "error", done: "check" })[row.session.kind] ?? ""
                        size: 20
                        turning: row.session.kind === "working"
                        color: ({ working: "#23467c", failed: "#8e2415", done: "#3f6b3a" })[row.session.kind] ?? "#6b4a2a"
                        RotationAnimator {
                            target: sign
                            running: row.session.kind === "working" && !root.card.still && !Theme.reduceMotion
                            from: 0
                            to: 360
                            duration: 2400
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) sign.rotation = 0
                        }
                    }
                    Words { x: 32; y: 3; width: when.x - 38; height: 21; font.pixelSize: 16; text: row.session.name }
                    Words {
                        id: when
                        x: 244 - width
                        y: 4
                        height: 20
                        font { pixelSize: 13; italic: true }
                        color: "#7d5d38"
                        text: (root.card.tools.length > 1 ? (root.card.tools.find(t => t.key === row.session.tool)?.name ?? "") + " · " : "") + root.card.ago(row.session.at)
                    }
                    Words { x: 32; y: 22; width: 212; height: 18; maximumLineCount: 1; font { pixelSize: 13; italic: true } color: row.calls ? "#8e2415" : "#7d5d38"; text: row.session.text }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "python3", "-I", root.card.pluginFolder + "/open.py", row.modelData, row.session.name, row.session.folder])
                    }
                }
            }
        }
        Words {
            x: 68
            y: 60
            width: 242
            height: 140
            visible: root.card.list.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font { pixelSize: 17; italic: true }
            color: "#7d5d38"
            text: root.card.tools.length === 0 ? "Choose your AI tools in this card's settings" : root.card.older > 0 ? "The desks are empty\n" + root.card.older + (root.card.older === 1 ? " older session still waits for you" : " older sessions still wait for you") : "The desks are empty"
        }
    }
}
