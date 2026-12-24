import QtQuick
import qs.Common
import qs.Modules.Plugins

PluginSettings {
    pluginId: "keyboardLight"

    ToggleSetting {
        settingKey: "smooth"
        label: "Smooth change"
        description: "Glides to a new colour. Off: changes at once"
        defaultValue: true
    }
}
