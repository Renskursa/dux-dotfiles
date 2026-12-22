import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "discordCard"

    GlassSettings {}

    ToggleSetting {
        settingKey: "behind"
        label: "Behind whoever is in the wallpaper"
        description: "They cover the edge of the card where they overlap. Needs dux-depth for the wallpaper"
        defaultValue: false
    }

    SelectionSetting {
        settingKey: "maxLines"
        label: "Lines per message"
        options: [
            { label: "3", value: "3" },
            { label: "6", value: "6" },
            { label: "12", value: "12" },
            { label: "All", value: "0" }
        ]
        defaultValue: "12"
    }

    ToggleSetting {
        settingKey: "roleColors"
        label: "Role colours"
        description: "Colour names like Discord does, instead of the theme colour"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "hideWhileSharing"
        label: "Hide messages while screen sharing"
        description: "Does not notice Sunshine or other tools that capture the display directly"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "hideWhenIdle"
        label: "Hide when no channel is open"
        defaultValue: false
    }
}
