import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import "../../../widgets-shared"
import "transition"
import "transition/styles.js" as Styles

// How workspaces change, for the theme that is on or for all of them. In Customize, or where that is not there in the settings.
PluginSettings {
    id: root
    pluginId: "workspaceSlide"
    property bool everywhere: true

    Choice {
        id: choice
        chosen: root.pluginService?.loadPluginData?.(root.pluginId, "chosen", {}) ?? {}
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS

        DDropdown {
            readonly property string itself: root.everywhere ? "Each theme its own" : "Its own: " + Styles.styles[choice.usual].title
            readonly property string picked: root.everywhere ? choice.chosen["*"] ?? "" : choice.picked
            width: parent.width
            text: "Transition"
            description: Styles.styles[picked || (root.everywhere ? "" : choice.usual)]?.about ?? ""
            currentValue: Styles.styles[picked]?.title ?? itself
            options: [itself, ...Object.values(Styles.styles).map(s => s.title)]
            onValueChanged: title => {
                const name = Object.keys(Styles.styles).find(n => Styles.styles[n].title === title) ?? "auto";
                choice.chosen = !root.everywhere ? choice.having(choice.theme, name) : name === "auto" ? {} : { "*": name };
                root.saveValue("chosen", choice.chosen);
            }
        }
        StyledText {
            visible: !Niri.gapLayers
            width: parent.width
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            text: "Nothing is drawn, workspaces only move: that takes a niri with a patch. Choose Workspace transitions in the install.sh of dux-dotfiles, then log out and in."
        }
    }

    ToggleSetting {
        visible: root.everywhere
        settingKey: "motion"
        label: "Move as the theme does"
        description: "A swell for the wave, a jump for the stars. Off: as without this"
        defaultValue: true
    }

    SliderSetting {
        visible: root.everywhere
        settingKey: "speed"
        label: "Speed"
        minimum: 50
        maximum: 200
        defaultValue: 100
        unit: "%"
    }

    SliderSetting {
        visible: root.everywhere && Niri.gapLayers
        settingKey: "strength"
        label: "Strength"
        description: "How much of the drawing you see"
        minimum: 20
        maximum: 100
        defaultValue: 100
        unit: "%"
    }
}
