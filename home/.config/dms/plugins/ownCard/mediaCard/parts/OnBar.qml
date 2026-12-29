import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "../../../../widgets-shared"

// Which of the bar's items step aside (BarItems): media while this card can be seen, the clock and its weather while the
// desktop clock can. Never on the lock screen: its card is another one, and the bar is not in sight there.
Item {
    id: root

    required property var card
    readonly property var panel: card.panel
    readonly property string screenName: card.screenName
    readonly property bool editing: BarWidgetService.editingBarId !== "" && BarWidgetService.editingScreenName === screenName

    readonly property bool hidesMedia: (card.pluginData.hideOnBar ?? true) && !editing && card.visible && !card.idle && !!panel && inView(card.at.x, card.at.y, card.width, card.height)
    readonly property bool hidesClock: (card.pluginData.hideClockOnBar ?? true) && !editing && !!panel && !!clock && inView(place.widgetX, place.widgetY, place.widgetWidth, place.widgetHeight)
    // The clock card can show the weather too, and then the bar's copy goes with the bar's clock.
    readonly property bool hidesWeather: hidesClock && Widgets.of(clock) === "clockCard" && (clock.config?.showWeather ?? true) && SettingsData.weatherEnabled
    Component.onCompleted: BarItems.add(root)
    Component.onDestruction: BarItems.remove(root)

    readonly property var clock: (SettingsData.desktopWidgetInstances ?? []).find(i => (i.widgetType === "desktopClock" || Widgets.of(i) === "clockCard") && i.enabled !== false && DesktopWidgetRegistry.showsOnScreen(i.config?.displayPreferences, panel?.screen)) ?? null
    DesktopWidgetGeometry {
        id: place
        instanceId: root.clock?.id ?? ""
        instanceData: root.clock
        screen: root.panel?.screen ?? null
    }

    // niri does not say where tiled windows are, only how wide they are. Columns start at the left edge
    // and scroll once they no longer fit, so their total width tells whether they reach a widget.
    function inView(left: real, top: real, w: real, h: real): bool {
        if (!CompositorService.isNiri || !screenName)
            return false;
        const workspace = NiriService.allWorkspaces.find(ws => ws.output === screenName && ws.is_active);
        if (!workspace)
            return false;
        const enough = 0.25; // of the widget may be hidden
        const gap = SettingsData.niriLayoutGapsOverride >= 0 ? SettingsData.niriLayoutGapsOverride : 4;
        const columns = {};
        for (const win of NiriService.windows) {
            if (win.workspace_id !== workspace.id || !win.layout)
                continue;
            const [tileWidth, tileHeight] = win.layout.tile_size;
            if (!win.is_floating) {
                const column = win.layout.pos_in_scrolling_layout?.[0] ?? 1;
                columns[column] = Math.max(columns[column] ?? 0, tileWidth);
                continue;
            }
            const at = win.layout.tile_pos_in_workspace_view;
            if (!at)
                continue;
            const overlapX = Math.min(left + w, at[0] + tileWidth) - Math.max(left, at[0]);
            const overlapY = Math.min(top + h, at[1] + tileHeight) - Math.max(top, at[1]);
            if (overlapX > 0 && overlapY > 0 && overlapX * overlapY > enough * w * h)
                return false;
        }
        const reach = Object.values(columns).reduce((sum, width) => sum + width + gap, 0);
        return reach <= left + w * enough;
    }
}
