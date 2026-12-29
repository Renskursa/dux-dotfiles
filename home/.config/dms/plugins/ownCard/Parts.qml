import QtQuick
import qs.Common
import qs.Services
import "../../widgets-shared"
import "../addons"

// Dux puts widgets above each other in the order of its lists, the first on top. This keeps these in the order of their z-index:
// on the desktop as soon as two that overlap are the wrong way round, on the lock screen once one has a number of its own.
PartsDaemon {
    id: root

    readonly property var live: Scene.widgets.filter(w => w && !w.lockScreen && w.card?.instanceId && w.width > 0)
    readonly property bool wrong: {
        if (DesktopWidgetRegistry.editing)
            return false;
        const place = {};
        SettingsData.desktopWidgetInstances.forEach((i, n) => place[i.id] = n);
        return live.some(a => live.some(b => a.zIndex > b.zIndex && a.over(b) && place[a.card.instanceId] > place[b.card.instanceId]));
    }
    onWrongChanged: if (wrong) settle.restart()
    Timer {
        id: settle
        interval: 300 // they may still be moving
        onTriggered: if (root.wrong) root.sort("desktopWidgetInstances", i => root.live.find(w => w.card.instanceId === i.id)?.zIndex ?? Scene.zOf(i.config))
    }

    function sortLock(): void {
        if (SettingsData.lockScreenWidgetInstances?.some(i => i.widgetType === "ownCard" && Number.isFinite(i.config?.z)))
            sort("lockScreenWidgetInstances", i => Widgets.of(i) === "loginCard" ? Infinity : Scene.zOf(i.config)); // that one covers what it replaces
    }
    Component.onCompleted: Qt.callLater(sortLock)
    Connections {
        target: SettingsData
        function onLockScreenWidgetInstancesChanged() { Qt.callLater(root.sortLock); }
    }

    function sort(key: string, z: var): void {
        const all = SettingsData[key];
        const own = all.filter(i => i.widgetType === "ownCard");
        // Of the same the order stays, which Qt does not see to.
        const sorted = own.map((it, n) => ({ it: it, n: n, z: z(it) })).sort((a, b) => a.z === b.z ? a.n - b.n : b.z - a.z).map(s => s.it);
        if (sorted.every((i, n) => i === own[n]))
            return;
        SettingsData[key] = all.map(i => i.widgetType === "ownCard" ? sorted.shift() : i);
        SettingsData.saveSettings();
    }
}
