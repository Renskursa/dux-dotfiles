import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Modules.Plugins

// What Customize in the theme picker has, for who installed something without that picker. Others get the way to it.
Column {
    id: root

    property var effects: [] // [effect, what it is]
    default property alias more: rest.data
    readonly property bool elsewhere: ["themesAndWallpaper", "themeSwitcher"].every(id => SettingsData.getPluginSetting(id, "enabled", false))

    width: parent?.width ?? 0
    spacing: Theme.spacingM

    DButton {
        visible: root.elsewhere
        text: "Customize how it looks"
        iconName: "tune"
        onClicked: Quickshell.execDetached(["dms", "ipc", "call", "themes", "customize"])
    }
    PluginSettings {
        id: switches
        width: parent.width
        visible: !root.elsewhere
        pluginId: "wallpaperScene"
        pluginService: PluginService
        Column {
            width: parent.width
            spacing: Theme.spacingM
            Repeater {
                model: root.elsewhere ? [] : root.effects
                ToggleSetting {
                    required property var modelData
                    settingKey: modelData[0]
                    label: modelData[1]
                    defaultValue: true
                }
            }
        }
    }
    Column {
        id: rest
        width: parent.width
        visible: !root.elsewhere
        spacing: Theme.spacingM
    }
}
