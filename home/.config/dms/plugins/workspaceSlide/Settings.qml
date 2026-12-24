import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.Plugins
import "../../widgets-shared"
import "transition"
import "transition/styles.js" as Styles

PluginSettings {
    id: root
    pluginId: "workspaceSlide"

    Choice {
        id: choice
        chosen: root.pluginService?.loadPluginData?.(root.pluginId, "chosen", {}) ?? {}
    }

    // Which one is kept for each theme, so this cannot be a SelectionSetting.
    Column {
        width: parent.width
        spacing: Theme.spacingS

        DDropdown {
            readonly property string itself: "The theme's own: " + Styles.styles[choice.usual].title
            width: parent.width
            text: "Transition"
            description: choice.title ? "For the theme " + choice.title + ": " + Styles.styles[choice.style].about : Styles.styles[choice.style].about
            currentValue: choice.picked ? Styles.styles[choice.style].title : itself
            options: [itself, ...Object.values(Styles.styles).map(s => s.title)]
            onValueChanged: title => {
                const name = Object.keys(Styles.styles).find(n => Styles.styles[n].title === title) ?? "auto";
                choice.chosen = choice.having(choice.theme, name);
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
        DButton {
            visible: Niri.gapLayers
            text: "Show it"
            iconName: "visibility"
            onClicked: Scene.preview = "transition"
        }
    }

    ToggleSetting {
        visible: Niri.gapLayers
        settingKey: "drawing"
        label: "Draw it"
        description: "Off: workspaces only move. For one theme: Super+F10, C"
        defaultValue: true
    }

    ToggleSetting {
        visible: Niri.gapLayers
        settingKey: "fingers"
        label: "Follow a swipe"
        description: "It goes along with three fingers on the touchpad, or else it starts when they are up. Needs libinput's tools and the group input; reads the touchpad only"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "motion"
        label: "Move as the theme does"
        description: "A swell for the wave, a jump for the stars. Off: as set in Dux under Animations"
        defaultValue: true
    }

    SliderSetting {
        settingKey: "speed"
        label: "Speed"
        description: "Of the theme's movement"
        minimum: 50
        maximum: 200
        defaultValue: 100
        unit: "%"
    }

    SliderSetting {
        visible: Niri.gapLayers
        settingKey: "strength"
        label: "Strength"
        description: "How much of the drawing you see"
        minimum: 20
        maximum: 100
        defaultValue: 100
        unit: "%"
    }
}
