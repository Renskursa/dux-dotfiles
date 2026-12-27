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

    SliderSetting {
        id: fps
        settingKey: "fps"
        label: "Frames per second"
        description: "How often the moving wallpaper is drawn while the desktop is in view. Lower uses less power"
        minimum: 4
        maximum: 60
        defaultValue: 16
        unit: " fps"
        onValueChanged: if (windowFps.value > value) windowFps.value = value
    }

    SliderSetting {
        id: windowFps
        settingKey: "windowFps"
        label: "With a window open"
        description: "When windows leave only part of the wallpaper in sight, it is drawn at this rate instead"
        minimum: 4
        maximum: fps.value
        defaultValue: 8
        unit: " fps"
        onValueChanged: if (value > fps.value) value = fps.value
    }

    SliderSetting {
        settingKey: "mouseFps"
        label: "Following the mouse"
        description: "How often the wallpaper leans toward the pointer while it moves"
        minimum: 4
        maximum: 60
        defaultValue: 30
        unit: " fps"
    }
}
