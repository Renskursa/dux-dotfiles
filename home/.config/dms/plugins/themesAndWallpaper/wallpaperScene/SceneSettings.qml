import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "wallpaperScene"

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

    EffectSettings {
        effects: [["light", "Light follows the music"], ["beam", "Turning beam"], ["depth", "Depth when the mouse moves"], ["motion", "Breath, hair and cloth in the wind"], ["dust", "Drifting dust"],
            ["weather", "Weather as it is outside"], ["rain", "Rain and hail"], ["snow", "Snow"], ["fog", "Fog"], ["lightning", "Lightning"], ["clouds", "Shadows of clouds"]]
    }
}
