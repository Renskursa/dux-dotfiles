import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// Lets any plugin of Dux bring more than QML: settings for the compositor that is running, and colours for other
// programs. apply.py writes those down for the plugins that are on. Once more, by hand: dms ipc call addons apply
Item {
    id: root

    // Set by Dux.
    property string pluginId: "addons"
    property var pluginService: null

    // Every plugin that is on and its parts (PartsDaemon.qml), as name=folder
    readonly property string on: {
        const enabled = id => SettingsData.getPluginSetting(id, "enabled", false);
        return [].concat(...Object.values(PluginService.availablePlugins).filter(p => enabled(p.id))
            .map(p => [`${p.id}=${p.pluginDirectory}`, ...Object.keys(p.parts ?? {}).filter(enabled).map(part => `${part}=${p.pluginDirectory}/${part}`)])).sort().join("\n");
    }
    onOnChanged: later.restart()

    function command(withPlugins: bool): var {
        return ["python3", "-I", Paths.strip(Qt.resolvedUrl("apply.py")), CompositorService.compositor, ...(withPlugins && on ? on.split("\n") : [])];
    }

    function apply(): void {
        // Before Dux knows its plugins, this would take everything away. The signals below bring it back here.
        if (CompositorService.compositor === "unknown" || !Object.keys(PluginService.availablePlugins).length)
            return;
        Proc.runCommand("addons.apply", command(true), (output, code) => {
            if (code !== 0)
                ToastService.showWarning("Add-ons", "Could not apply them; see the journal of dms.");
            for (const line of output.split("\n")) {
                if (line === "colours")
                    regenerate();
                else if (line.startsWith("say "))
                    ToastService.showWarning("Add-ons", line.slice(4));
            }
        });
    }

    // Dux skips a theme run when its own settings are as before, and knows nothing of new templates. Forgetting the last
    // run is what Dux itself does after one that failed.
    function regenerate(): void {
        CacheData.set("matugenAppliedKey", "");
        Theme.generateSystemThemesFromCurrentTheme();
    }

    Component.onCompleted: later.restart()
    // Switched off, not merely closed with Dux: then what it added goes too.
    Component.onDestruction: {
        if (!SettingsData.getPluginSetting(pluginId, "enabled", false))
            Quickshell.execDetached(command(false));
    }

    // Several plugins often change at once.
    Timer {
        id: later
        interval: 800
        onTriggered: root.apply()
    }

    Connections {
        target: PluginService
        function onPluginLoaded() {
            later.restart();
        }
        function onPluginUnloaded() {
            later.restart();
        }
        function onPluginListUpdated() {
            later.restart();
        }
    }

    Connections {
        target: CompositorService
        function onCompositorChanged() {
            later.restart();
        }
    }

    IpcHandler {
        target: "addons"

        function apply(): string {
            later.restart();
            return "applying";
        }
    }
}
