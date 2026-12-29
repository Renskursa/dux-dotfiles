import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "clockCard"

    SelectionSetting {
        id: face
        settingKey: "face"
        label: "Look"
        options: [
            { label: "Digits", value: "digits" },
            { label: "Hours over minutes", value: "stacked" },
            { label: "Day of the week", value: "day" },
            { label: "Lamps", value: "dots" },
            { label: "Hands", value: "hands" },
            { label: "Words (English)", value: "words" },
            { label: "Custom code", value: "custom" }
        ]
        defaultValue: "digits"
    }

    CodeSetting {
        visible: face.value === "custom"
        settingKey: "code"
    }

    GlassSettings {}

    ToggleSetting {
        settingKey: "showDate"
        label: "Date"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showWeather"
        label: "Weather"
        description: "Shows the temperature after the date. The bar's weather hides while this clock can be seen."
        defaultValue: true
    }
}
