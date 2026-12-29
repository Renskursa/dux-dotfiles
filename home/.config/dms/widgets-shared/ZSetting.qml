import QtQuick
import qs.Common

// In a widget's settings: its z-index among the others and what is in the wallpaper. Customize has all of them in one list.
Item {
    id: root

    readonly property var settings: {
        let above = parent;
        while (above && !("pluginId" in above && "saveValue" in above))
            above = above.parent;
        return above;
    }
    width: parent?.width ?? 0
    height: Math.max(words.height, field.height)
    onSettingsChanged: loadValue()
    function loadValue(): void {
        field.usual = settings?.loadValue("behind", false) ? Scene.behind : Scene.front;
        field.chosen = settings?.loadValue("z", undefined);
    }

    Column {
        id: words
        anchors { left: parent.left; right: field.left; rightMargin: Theme.spacingM; verticalCenter: parent.verticalCenter }
        Label { text: "Z-index"; font.weight: Font.Medium }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            text: "Higher is closer to you. Whoever is in the wallpaper has 20 and covers what has less." + (["themesAndWallpaper", "themeSwitcher"].every(id => SettingsData.getPluginSetting(id, "enabled", false)) ? " See all with Super+F10, C" : "")
        }
    }
    ZField {
        id: field
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        onPicked: z => {
            root.settings.saveValue("z", z);
            chosen = z;
        }
    }
}
