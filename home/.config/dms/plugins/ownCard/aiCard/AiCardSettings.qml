import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"
import "."

PluginSettings {
    id: root
    pluginId: "aiCard"

    Column {
        width: parent?.width ?? 0
        spacing: Theme.spacingM

        // Dux calls this for everything in here when a setting was changed elsewhere.
        function loadValue(): void {
            for (const c of children)
                c.loadValue?.();
        }

        Repeater {
            model: Tools.all
            ToggleSetting {
                required property var modelData
                settingKey: modelData.key
                label: modelData.label
                description: modelData.note ?? ""
                defaultValue: modelData.on
            }
        }
    }

    GlassSettings {}
}
