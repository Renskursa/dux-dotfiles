import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "mediaCard"

    GlassSettings { background: "art"; darkness: 15 }

    ToggleSetting {
        settingKey: "behind"
        label: "Behind whoever is in the wallpaper"
        description: "They cover the edge of the card where they overlap. Needs dux-depth for the wallpaper"
        defaultValue: false
    }

    SelectionSetting {
        settingKey: "artStyle"
        label: "Artwork shape"
        options: [
            { label: "Same as dash", value: "dash" },
            { label: "Cookie", value: "cookie" },
            { label: "Squircle", value: "squircle" },
            { label: "Disc", value: "disc" },
            { label: "Circle", value: "circle" },
            { label: "Slanted", value: "slanted" },
            { label: "Rounded square", value: "square" }
        ]
        defaultValue: "dash"
    }

    ToggleSetting {
        settingKey: "showSeekbar"
        label: "Seekbar"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showLyrics"
        label: "Live lyrics"
        description: "Show the current lyric in place of the artist"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "hideWhenIdle"
        label: "Hide when nothing is playing"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "hideOnBar"
        label: "Hide media on the bar"
        description: "While this card is in view on the same monitor"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "hideClockOnBar"
        label: "Hide the clock on the bar"
        description: "While the desktop clock is in view on the same monitor"
        defaultValue: true
    }
}
