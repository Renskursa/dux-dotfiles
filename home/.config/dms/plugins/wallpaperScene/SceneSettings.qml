import QtQuick
import qs.Common
import qs.Modules.Plugins

// What every wallpaper starts with; Customize in the theme picker changes it for one.
PluginSettings {
    id: root
    pluginId: "wallpaperScene"

    ToggleSetting {
        settingKey: "light"
        label: "Light follows the music"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "depth"
        label: "Depth when the mouse moves"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "behind"
        label: "Clock and cards behind whoever is in the wallpaper"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "motion"
        label: "Breath, hair and cloth in the wind"
        description: "In wallpapers that are made for it"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "weather"
        label: "Weather"
        description: "As it is outside. See all kinds: dms ipc call scene preview all"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "rain"
        label: "Rain and hail"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "snow"
        label: "Snow"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "fog"
        label: "Fog"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "lightning"
        label: "Lightning"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "dust"
        label: "Dust in the light"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "clouds"
        label: "Shadows of clouds"
        defaultValue: true
    }

    StringSetting {
        settingKey: "screen"
        label: "Screens"
        description: "largest, all, or names with commas between, such as DP-1, HDMI-A-1"
        defaultValue: "largest"
    }
}
