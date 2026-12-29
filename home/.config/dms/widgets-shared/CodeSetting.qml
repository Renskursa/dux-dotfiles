import QtQuick
import qs.Common

// In a card's settings: which code of your own draws it. It is written in Customize, or here where that is not there.
CodeEditor {
    id: root

    property string settingKey: "look"
    readonly property var settings: {
        let above = parent;
        while (above && !("pluginId" in above && "saveValue" in above))
            above = above.parent;
        return above;
    }

    card: settingKey === "look" ? settings?.pluginId ?? "" : ""
    editing: !["themesAndWallpaper", "themeSwitcher"].every(id => SettingsData.getPluginSetting(id, "enabled", false))
    onPicked: name => settings.saveValue(settingKey, name)
    onSettingsChanged: loadValue()
    function loadValue(): void {
        chosen = settings?.loadValue(settingKey, "") ?? "";
    }
}
