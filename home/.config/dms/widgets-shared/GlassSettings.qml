import QtQuick
import qs.Common
import qs.Modules.Plugins

// The settings of a card's glass, the same for every card.
Column {
    id: root

    property string background: "surface"
    property int darkness: 40

    width: parent.width
    spacing: Theme.spacingL

    // Dux only asks its direct children to read their values.
    function loadValue(): void {
        for (const setting of [kind, dark, clear, own])
            setting.loadValue();
    }

    SelectionSetting {
        id: kind
        settingKey: "background"
        label: "Background"
        options: [
            { label: "Glass with album art", value: "art" },
            { label: "Plain glass", value: "surface" },
            { label: "Stone", value: "stone" },
            { label: "None", value: "none" }
        ]
        defaultValue: root.background
    }
    StringSetting {
        id: own
        settingKey: "look"
        label: "Look of your own"
        description: "A folder in ~/.config/dms/looks with code for this card"
        defaultValue: ""
    }
    SliderSetting {
        id: clear
        visible: kind.value !== "none"
        settingKey: "transparency"
        label: "Transparency"
        description: "How much of the wallpaper shows through, without blur"
        defaultValue: 0
        unit: "%"
    }
    SliderSetting {
        id: dark
        visible: kind.value !== "none" && kind.value !== "stone"
        settingKey: "backgroundOpacity"
        label: "Glass darkness"
        description: "Before a bright part of the wallpaper it gets darker by itself, so that text stays readable"
        defaultValue: root.darkness
        unit: "%"
    }
}
