pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// Where a card is. On the desktop every card is a window of its own; in Dux's edit mode all of them are
// items in one window as large as the screen, and there a card has to look up where it was put.
Item {
    id: root

    // Read inside a binding, this follows the card while it is dragged.
    function inWindow(item: Item): point {
        let x = 0;
        let y = 0;
        for (let i = item; i; i = i.parent) {
            x += i.x;
            y += i.y;
        }
        return Qt.point(x, y);
    }
    function onScreen(item: Item, panel: var): point {
        const at = inWindow(item);
        return Qt.point(at.x + (panel?.margins?.left ?? 0), at.y + (panel?.margins?.top ?? 0));
    }

    // === Blur by the compositor ===
    // A window has one blur region, so cards sharing a window have theirs joined.
    property var blurred: []

    function blur(panel: var, region: var, on: bool): void {
        const touched = blurred.filter(b => b.region === region).map(b => b.panel).concat(panel);
        blurred = blurred.filter(b => b.region !== region && b.panel).concat(on && panel ? [{ panel: panel, region: region }] : []);
        for (const p of touched) {
            if (!p?.BackgroundEffect)
                continue;
            const regions = blurred.filter(b => b.panel === p).map(b => b.region);
            const old = p.BackgroundEffect.blurRegion;
            p.BackgroundEffect.blurRegion = regions.length > 1 ? joined.createObject(root, { regions: regions }) : regions[0] ?? null;
            if (old?.joinsCards)
                old.destroy();
        }
    }
    Component {
        id: joined
        Region { readonly property bool joinsCards: true }
    }
}
