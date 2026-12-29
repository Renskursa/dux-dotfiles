import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services

// A plugin of Dux made of parts that are switched on and off by themselves. Its plugin.json names them under "parts", and each
// has a folder of that name with what an add-on can have. In Dux's settings a part counts as a plugin, with its own "enabled".
//   dms ipc call windowsAndWorkspaces enable windowEffects      (or: disable; the plugin's id is what to call)
Item {
    id: root

    // Set by Dux.
    property string pluginId
    property var pluginService: null

    readonly property var parts: PluginService.availablePlugins[pluginId]?.parts ?? {}
    readonly property string names: Object.keys(parts).join(" ")

    Repeater {
        model: root.names.split(" ").filter(Boolean)
        Loader {
            required property string modelData
            readonly property string file: root.parts[modelData]?.component ?? ""
            readonly property bool on: file !== "" && SettingsData.getPluginSetting(modelData, "enabled", false)
            onOnChanged: load()
            Component.onCompleted: load()
            function load(): void {
                if (on === (source.toString() !== ""))
                    return;
                if (on)
                    setSource(Paths.toFileUrl(`${PluginService.getPluginPath(root.pluginId)}/${modelData}/${file}`), { pluginId: modelData, pluginService: root.pluginService });
                else
                    source = "";
            }
        }
    }

    function set_(part: string, on: bool): string {
        if (!(part in parts))
            return "The parts are: " + names;
        pluginService.savePluginData(part, "enabled", on);
        return `PART_${on ? "ENABLE" : "DISABLE"}_SUCCESS: ${part}`;
    }
    IpcHandler {
        target: root.pluginId

        function enable(part: string): string {
            return root.set_(part, true);
        }
        function disable(part: string): string {
            return root.set_(part, false);
        }
    }
}
