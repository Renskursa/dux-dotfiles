import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "serversCard"

    GlassSettings {}

    StringSetting {
        settingKey: "servers"
        label: "Servers"
        description: "With commas between: Minecraft my-server, Terraria my-server:7777 me@my-server (the login is optional, to see who is on)"
        defaultValue: ""
    }
}
