import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"

PluginSettings {
    id: root
    pluginId: "workspaceSlide"

    ToggleSetting {
        visible: Niri.gapLayers
        settingKey: "fingers"
        label: "Follow a swipe"
        description: "It goes along with three fingers on the touchpad, or else it starts when they are up. Needs libinput's tools and the group input; reads the touchpad only"
        defaultValue: true
    }

    // The rest is in Customize, for each theme by itself.
    EffectSettings {
        effects: Niri.gapLayers ? [["workspaces", "Drawn as they change"]] : []
        Style { width: parent.width; pluginService: root.pluginService }
    }
}
