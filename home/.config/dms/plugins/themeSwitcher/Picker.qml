import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Common
import qs.Services
import "../../widgets-shared"

// All themes side by side, over a blurred view of the chosen one.
PanelWindow {
    id: root

    required property var daemon
    readonly property var chosen: daemon.themes[list.currentIndex] ?? null
    signal gone
    property bool naming: false
    property bool sure: false // the second press removes
    onChosenChanged: sure = false

    screen: CompositorService?.getFocusedScreen?.() ?? Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "dux-themes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: daemon.picking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function use(): void {
        chosen.current ? daemon.picking = false : daemon.use(chosen.name);
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: 0
        onOpacityChanged: if (opacity === 0 && !root.daemon.picking) root.gone()
        Component.onCompleted: opacity = Qt.binding(() => root.daemon.picking ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        focus: true
        Keys.onPressed: event => {
            const step = ({ [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Backtab]: -1, [Qt.Key_Tab]: 1, [Qt.Key_H]: -1, [Qt.Key_L]: 1 })[event.key];
            if (step)
                list.go(step);
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                root.use();
            else if (event.key === Qt.Key_Escape)
                root.daemon.picking = false;
            else if (event.key === Qt.Key_C)
                root.daemon.customize(root.chosen.name);
            else if (event.key === Qt.Key_S)
                root.naming = true;
            else if (event.key === Qt.Key_Delete)
                removal.press();
            else
                return;
            event.accepted = true;
        }

        // === Behind ===
        Rectangle { anchors.fill: parent; color: Theme.surface }
        Repeater {
            model: root.daemon.themes
            Image {
                required property var modelData
                required property int index
                anchors.fill: parent
                source: modelData.wallpaper.startsWith("/") ? "file://" + modelData.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
                sourceSize.width: 320
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: opacity > 0
                opacity: index === list.currentIndex && status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 450 } }
                layer.enabled: visible
                layer.textureSize: Qt.size(480, 270)
                layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 48 }
            }
        }
        Rectangle { anchors.fill: parent; color: Theme.withAlpha(Theme.surface, 0.62) }
        MouseArea { anchors.fill: parent; onClicked: root.naming ? root.naming = false : root.daemon.picking = false }

        // === The themes ===
        ListView {
            id: list
            readonly property real cardWidth: Math.min(width * 0.38, stage.height * 0.52 * 16 / 9)
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -stage.height * 0.05 }
            height: cardWidth * 9 / 16
            orientation: ListView.Horizontal
            interactive: false
            spacing: -cardWidth * 0.12
            model: root.daemon.themes
            currentIndex: Math.max(0, root.daemon.themes.findIndex(t => t.current))
            preferredHighlightBegin: (width - cardWidth) / 2
            preferredHighlightEnd: (width + cardWidth) / 2
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: settled ? 380 : 0
            cacheBuffer: width * 2
            property bool settled: false
            Timer { running: true; interval: 100; onTriggered: list.settled = true }

            function go(step: int): void {
                currentIndex = (currentIndex + step + count) % count;
            }

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool here: ListView.isCurrentItem
                width: list.cardWidth
                height: list.height
                z: here ? 1 : 0
                scale: here ? 1 : 0.72
                Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.cornerRadiusXL ?? 28
                    color: Theme.surfaceContainer
                    Image {
                        anchors.fill: parent
                        source: card.modelData.picture.startsWith("/") ? "file://" + card.modelData.picture.split("/").map(encodeURIComponent).join("/") : ""
                        sourceSize.width: 1600
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // Those at the side step back, like windows without the focus.
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.surface
                        opacity: card.here ? 0 : over.containsMouse ? 0.25 : 0.5
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.here ? root.use() : list.currentIndex = card.index
                }
            }
        }
        WheelHandler {
            property real sum: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                sum += event.angleDelta.y || event.angleDelta.x;
                if (Math.abs(sum) >= 120) {
                    list.go(sum > 0 ? -1 : 1);
                    sum = 0;
                }
            }
        }

        // === Its name, or a new one ===
        Item {
            id: heading
            anchors { top: list.bottom; topMargin: stage.height * 0.035; horizontalCenter: parent.horizontalCenter }
            width: list.cardWidth
            height: Theme.fontSizeXLarge * 2.6

            Label {
                anchors.centerIn: parent
                visible: !root.naming
                width: Math.min(implicitWidth, stage.width - 48)
                elide: Text.ElideRight
                text: root.chosen?.title ?? ""
                font.pixelSize: Theme.fontSizeXLarge * 2
                font.variableAxes: ({ "wght": 700, "wdth": 25, "ROND": 100, "GRAD": 100 })
            }
            Rectangle {
                anchors.centerIn: parent
                visible: root.naming
                width: Math.min(420, stage.width - 48)
                height: parent.height
                radius: height / 2
                color: Theme.surfaceContainerHigh
                TextInput {
                    id: input
                    anchors { fill: parent; leftMargin: 24; rightMargin: 24 }
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.surfaceText
                    selectionColor: Theme.primary
                    font { family: Theme.fontFamily; pixelSize: Theme.fontSizeXLarge }
                    maximumLength: 40
                    clip: true
                    onVisibleChanged: visible ? (text = "", forceActiveFocus()) : stage.forceActiveFocus()
                    onAccepted: text.trim() ? root.daemon.save(text.trim()) : root.naming = false
                    Keys.onEscapePressed: root.naming = false
                    Label {
                        anchors.centerIn: parent
                        visible: !input.text
                        text: "Name of the new theme"
                        color: Theme.surfaceTextMedium
                        font.pixelSize: Theme.fontSizeLarge
                    }
                }
            }
        }

        // === What can be done ===
        Row {
            anchors { top: heading.bottom; topMargin: Theme.spacingM; horizontalCenter: parent.horizontalCenter }
            spacing: Theme.spacingS
            scale: Math.min(1, (stage.width - 32) / Math.max(1, width))
            transformOrigin: Item.Top

            Pill {
                visible: !root.naming
                strong: !(root.chosen?.current ?? false)
                icon: root.daemon.busy ? "hourglass_top" : strong ? "palette" : "check"
                text: strong ? "Use" : "In use"
                onPressed: root.use()
            }
            Pill {
                visible: !root.naming
                icon: "tune"
                text: "Customize"
                onPressed: root.daemon.customize(root.chosen.name)
            }
            Pill {
                icon: root.naming ? "check" : "bookmark_add"
                text: root.naming ? "Save" : "Save this desktop"
                strong: root.naming
                onPressed: root.naming ? input.accepted() : root.naming = true
            }
            Pill {
                id: removal
                readonly property bool own: !(root.chosen?.shipped ?? true)
                visible: !root.naming && (own || (root.chosen?.changed ?? false))
                icon: own ? "delete" : "restart_alt"
                text: root.sure ? (own ? "Delete it?" : "Undo your changes?") : own ? "Delete" : "Start afresh"
                onPressed: press()
                function press(): void {
                    if (visible)
                        root.sure ? root.daemon.remove(root.chosen.name) : root.sure = true;
                }
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string icon: ""
        property string text: ""
        property bool strong: false
        signal pressed
        readonly property color ink: strong ? Theme.primaryText : Theme.surfaceText
        width: inside.width + 36
        height: 44
        radius: height / 2
        color: strong ? Theme.primary : Theme.withAlpha(Theme.surfaceContainerHigh, 0.8)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: pill.ink
            opacity: area.pressed ? 0.12 : area.containsMouse ? 0.08 : 0
        }
        Row {
            id: inside
            anchors.centerIn: parent
            spacing: 8
            Icon { anchors.verticalCenter: parent.verticalCenter; name: pill.icon; size: 20; color: pill.ink }
            Label { anchors.verticalCenter: parent.verticalCenter; text: pill.text; color: pill.ink; font.weight: Font.Medium }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.pressed()
        }
    }
}
