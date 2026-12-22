pragma Singleton

import QtQuick
import Quickshell
import qs.Common
import qs.Services

// Media, clock and weather in the bar step aside while their cards can be seen. This lives as long as Dux does: cards
// come and go, also two at a time, and one that took over a hidden item would later put it "back" to hidden.
Item {
    id: root

    property var cards: []
    function add(card: var): void { cards = cards.concat([card]); }
    function remove(card: var): void { cards = cards.filter(c => c && c !== card); }

    Instantiator {
        model: Quickshell.screens
        Item {
            id: side
            required property var modelData
            readonly property string name: modelData?.name ?? ""
            readonly property var here: root.cards.filter(c => c?.screenName === name)

            // With media, clock and weather in the middle of the bar, the clock is what the group centres on. The
            // moment it is gone the bar re-centres what is left in one jump. So it keeps a sliver of width, and
            // whichever neighbour stays slides to the middle by itself.
            readonly property bool clockCentred: {
                const bar = (SettingsData.barConfigs ?? []).find(b => b.enabled !== false && SettingsData.barConfigCoversScreen(b, side.modelData));
                return SettingsData.centeringMode !== "geometric" && (bar?.centerWidgets ?? []).map(w => w?.id ?? w).join() === "music,clock,weather";
            }
            BarItemHider {
                id: mediaHider
                widgetId: "music"
                screenName: side.name
                hidden: side.here.some(c => c?.hidesMedia)
                slide: (barItem?.width ?? 0) / 2 * (1 - (clockHider?.reveal ?? 1)) * (1 - (weatherHider?.reveal ?? 1))
                sliding: side.clockCentred && (clockHider?.driving ?? false)
            }
            BarItemHider {
                id: clockHider
                widgetId: "clock"
                screenName: side.name
                leastWidth: side.clockCentred ? 0.01 : 0
                hidden: side.here.some(c => c?.hidesClock)
            }
            BarItemHider {
                id: weatherHider
                widgetId: "weather"
                screenName: side.name
                hidden: side.here.some(c => c?.hidesWeather)
                slide: -(barItem?.width ?? 0) / 2 * (1 - (clockHider?.reveal ?? 1)) * (mediaHider.barItem ? 1 - mediaHider.reveal : 1)
                sliding: side.clockCentred && (clockHider?.driving ?? false)
            }
        }
    }

    // Shrinks and fades a bar item away. The bar lays its neighbours out by the item's width on every
    // frame, so they slide along.
    component BarItemHider: Item {
        id: hider

        required property string widgetId
        required property string screenName
        required property bool hidden
        property var barItem: null
        property bool attached: true
        property real leastWidth: 0
        // Moves the item sideways, for one that stays while the item in the middle goes.
        property real slide: 0
        property bool sliding: false
        property real reveal: hidden ? 0 : 1
        // The item's own bindings come back once nothing is hidden.
        readonly property bool driving: attached && !!barItem && reveal < 1

        visible: false

        Behavior on reveal {
            enabled: !Theme.reduceMotion
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveFastSpatial
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }

        function find(): void {
            const found = BarWidgetService.getWidget(widgetId, screenName);
            if (found === barItem)
                return;
            attached = false;
            barItem = found;
            attached = true;
        }

        Component.onCompleted: find()

        Binding {
            target: hider.barItem
            when: hider.driving && !(hider.barItem?.isVerticalOrientation ?? false)
            property: "width"
            value: Math.max(hider.leastWidth, (hider.barItem?.visualWidth ?? 0) * hider.reveal)
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: hider.barItem
            when: hider.driving && (hider.barItem?.isVerticalOrientation ?? false)
            property: "height"
            value: (hider.barItem?.visualHeight ?? 0) * hider.reveal
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: hider.barItem
            when: hider.attached && !!hider.barItem && hider.sliding
            property: "x"
            value: hider.slide
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: hider.barItem?.visualContent ?? null
            when: hider.driving
            property: "scale"
            value: hider.reveal
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding {
            target: hider.barItem?.visualContent ?? null
            when: hider.driving
            property: "opacity"
            value: Math.max(0, Math.min(1, (hider.reveal - 0.15) / 0.6))
            restoreMode: Binding.RestoreBindingOrValue
        }

        Connections {
            target: BarWidgetService
            function onWidgetRegistered(widgetId) {
                if (widgetId === hider.widgetId)
                    Qt.callLater(hider.find);
            }
            function onWidgetUnregistered(widgetId) {
                if (widgetId === hider.widgetId)
                    Qt.callLater(hider.find);
            }
        }
    }
}
