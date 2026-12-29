import QtQuick
import qs.Modules.Plugins
import "../../widgets-shared"

PluginSettings {
    pluginId: "ownCard"

    GlassSettings {
        code { settingKey: "code"; kind: "widget" }
    }
}
