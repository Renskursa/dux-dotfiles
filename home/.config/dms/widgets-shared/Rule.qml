import QtQuick
import Quickshell
import qs.Common
import qs.Services

// Logic for a widget: when something is so or happens, its Acts are on. Made from blocks in the workshop (Super+F10, C), or written.
// There is one of it for each widget that "// for:" in its file names, or for all. All that the widget has is in "card".
Item {
    id: rule

    readonly property var card: parent?.card ?? null
    readonly property Item widget: parent?.widget ?? null

    // === When: any of these ===
    property bool on: false    // while this is so
    property var changes: null // each time this is something else
    property int every: 0      // each time so many seconds went by
    property bool click: false // at a click on it
    property bool start: false // as it appears
    property bool only: true   // and only if this is so
    property int hold: 1500    // how long the Acts stay on after something happened, in ms

    // === What one can ask for, next to the card ===
    readonly property bool hovered: mouse.hovered
    readonly property bool playing: MprisController.activePlayer?.isPlaying ?? false
    readonly property real loud: Scene.level // 0 to 1
    readonly property bool gaming: Game.playing
    readonly property bool sharing: PrivacyService.screensharingActive
    readonly property bool windows: Scene.of(card?.screenName ?? "")?.shared ?? false
    readonly property int hour: clock.date.getHours()
    readonly property int weekday: clock.date.getDay() || 7 // 1 is Monday

    readonly property bool active: (on && only) || held.running
    function happen(): void {
        if (widget && only)
            held.restart();
    }
    function attempt(): void { // whatever "only" says
        held.restart();
    }

    property bool ready: false
    readonly property string changed: JSON.stringify(changes) ?? ""
    onChangedChanged: if (ready) happen()
    Component.onCompleted: {
        PrivacyService.refCount++;
        ready = true;
        if (start)
            happen();
    }
    Component.onDestruction: PrivacyService.refCount--

    anchors.fill: parent
    Timer { id: held; interval: Math.max(50, rule.hold) }
    Timer { interval: 1000 * Math.max(1, rule.every); repeat: true; running: rule.every > 0 && rule.widget !== null && !(rule.card?.unseen ?? false); onTriggered: rule.happen() }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    HoverHandler { id: mouse }
    TapHandler { enabled: rule.click; onTapped: rule.happen() }
    Connections {
        target: Themes
        function onTried(path: string): void {
            if (path === rule.parent?.path)
                rule.attempt();
        }
    }

    // Each line of text that the widget shows now, for bars over it
    function lines(): var {
        const found = [];
        const look = item => {
            if (!item.visible || item.opacity < 0.05 || found.length > 80)
                return;
            if (typeof item.contentWidth === "number" && "lineCount" in item && item.text && !("filled" in item && "name" in item)) {
                const count = Math.max(1, item.lineCount), tall = item.contentHeight / count, wide = Math.min(item.contentWidth, item.width || item.contentWidth);
                const x = item.horizontalAlignment === Text.AlignHCenter ? (item.width - wide) / 2 : item.horizontalAlignment === Text.AlignRight ? item.width - wide : 0;
                const y = item.verticalAlignment === Text.AlignVCenter ? (item.height - item.contentHeight) / 2 : item.verticalAlignment === Text.AlignBottom ? item.height - item.contentHeight : 0;
                for (let i = 0; i < count; i++) {
                    const box = item.mapToItem(rule, x, y + i * tall, i === count - 1 && count > 1 ? wide * 0.7 : wide, tall);
                    if (box.y + box.height > 0 && box.y < rule.height && box.width > 1)
                        found.push([box.x - 2, box.y + 1, box.width + 4, box.height - 2]);
                }
            }
            for (const child of item.children)
                look(child);
        };
        if (widget)
            look(widget);
        return found;
    }
}
