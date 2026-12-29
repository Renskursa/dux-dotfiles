import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Widgets
import qs.DCommon.Widgets

PluginSettings {
    id: root
    pluginId: "rgbLights"

    property var found: ({ state: "", lights: [] })
    property var off: []

    function refresh() {
        found = pluginService?.getGlobalVar?.(pluginId, "found", null) ?? { state: "switched off", lights: [] };
        off = loadValue("off", []);
    }
    onPluginServiceChanged: refresh()
    Component.onCompleted: refresh()

    Connections {
        target: root.pluginService
        ignoreUnknownSignals: true
        function onGlobalVarChanged(id, name) {
            if (id === root.pluginId)
                root.refresh();
        }
        function onPluginDataChanged(id) {
            if (id === root.pluginId)
                root.refresh();
        }
    }

    SliderSetting {
        settingKey: "brightness"
        label: "Brightness"
        minimum: 0
        maximum: 100
        defaultValue: 100
        unit: "%"
    }

    ToggleSetting {
        settingKey: "spread"
        label: "Several colours"
        description: "The theme's three colours run over each keyboard, fan and strip. Off: all in its main colour"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "smooth"
        label: "Smooth change"
        description: "Glides to a new colour, where the light can do that. Off: changes at once"
        defaultValue: true
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS

        StyledText {
            width: parent.width
            text: root.found.lights.length ? "Lights" : "No lights: " + (root.found.state === "ready" ? "OpenRGB found none" : root.found.state)
            font.pixelSize: Theme.fontSizeLarge
            color: Theme.surfaceText
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: root.found.lights

            DToggle {
                required property var modelData
                width: parent.width
                text: modelData.id
                description: modelData.note
                enabled: modelData.works
                checked: modelData.works && !root.off.includes(modelData.id)
                onToggled: on => {
                    root.off = root.off.filter(id => id !== modelData.id).concat(on ? [] : [modelData.id]);
                    root.saveValue("off", root.off);
                }
            }
        }
    }

    ToggleSetting {
        settingKey: "start"
        label: "Start OpenRGB"
        description: "In the background, when its server is not running yet. The keyboard of an ASUS TUF laptop does not need it"
        defaultValue: true
    }

    StringSetting {
        settingKey: "server"
        label: "Another server"
        description: "OpenRGB on another computer, as host or host:port. Empty: this one"
        defaultValue: ""
    }
}
