pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import qs.Common
import qs.DCommon.Widgets

// The messages, newest at the bottom.
Item {
    id: root
    required property var card
    required property var glass
    property bool active: true

    Item {
        id: topFade
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: Math.min(1, Theme.spacingXL / Math.max(1, list.height)); color: "white" }
            }
        }
    }

    Flickable {
        id: list

        readonly property real step: 100
        readonly property real bottomY: Math.max(0, contentHeight - height)
        property real goal: 0
        // Follows new messages until someone scrolls up.
        property bool pinned: true

        anchors.fill: parent
        visible: !root.card.covered
        clip: true
        // Older messages fade out under the header. A mask, as the glass has no one colour to fade to.
        layer.enabled: contentY > 0.5
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: topFade
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, messageColumn.implicitHeight)

        function clamp(y: real): real {
            return Math.max(0, Math.min(bottomY, y));
        }

        function toBottom(): void {
            glide.stop();
            pinned = true;
            contentY = bottomY;
        }

        // Quick notches add up instead of restarting from wherever the glide has got to.
        function scrollBy(distance: real): void {
            cancelFlick();
            goal = clamp((glide.running ? goal : contentY) + distance);
            pinned = goal >= bottomY - 1;
            if (Theme.reduceMotion) {
                contentY = goal;
                return;
            }
            glide.start();
        }

        onBottomYChanged: {
            if (pinned)
                toBottom();
            else if (contentY > bottomY)
                contentY = bottomY;
        }
        onDragStarted: {
            glide.stop();
            pinned = false;
        }
        onMovementEnded: pinned = contentY >= bottomY - 1

        Connections {
            target: root.card
            function onChannelIdChanged() {
                list.toBottom();
            }
        }

        // A critically damped spring towards the goal. It keeps its speed when the goal moves, so a run
        // of notches is one continuous motion.
        FrameAnimation {
            id: glide

            // 95% of the way there within Dux's effects duration (200 ms), so it follows the
            // animation speed setting too.
            readonly property real stiffness: 4740 / Math.max(50, Theme.expressiveDurations.expressiveEffects)
            property real velocity: 0

            onRunningChanged: {
                if (!running)
                    velocity = 0;
            }
            onTriggered: {
                const dt = Math.min(frameTime, 0.05);
                const offset = list.contentY - list.goal;
                const push = (velocity + stiffness * offset) * dt;
                const decay = Math.exp(-stiffness * dt);
                velocity = (velocity - stiffness * push) * decay;
                const next = list.goal + (offset + push) * decay;
                if (Math.abs(next - list.goal) < 0.3 && Math.abs(velocity) < 5) {
                    list.contentY = list.goal;
                    stop();
                    return;
                }
                list.contentY = list.clamp(next);
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            // Everything takes the spring. Wheels can carry a pixelDelta and a touchpad device type too
            // (Qt 6.12 on Wayland), so neither tells a touchpad apart.
            onWheel: event => {
                if (event.angleDelta.y !== 0)
                    list.scrollBy(-event.angleDelta.y / 120 * list.step);
                else
                    list.scrollBy(-event.pixelDelta.y * 2);
                event.accepted = true;
            }
        }

        ScrollBar.vertical: DScrollbar {
            targetFlickable: list
        }

        // A plain column, not a ListView: there are 40 messages at most, and with every height known the
        // scroll range is exact.
        Column {
            id: messageColumn
            // Few messages sit at the bottom, next to the message box.
            y: Math.max(0, list.height - implicitHeight)
            width: list.width

            Repeater {
                model: ScriptModel {
                    values: root.active ? root.card.messages.map(m => m.id) : []
                }
                delegate: Message {
                    card: root.card
                    glass: root.glass
                    width: list.width
                }
            }
        }
    }
}
