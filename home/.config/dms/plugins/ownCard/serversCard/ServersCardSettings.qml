import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../../widgets-shared"
import "."

PluginSettings {
    id: root
    pluginId: "serversCard"

    ServerList {}

    SelectionSetting {
        settingKey: "under"
        label: "Under each name"
        options: [
            { label: "Who is playing", value: "players" },
            { label: "Address", value: "address" },
            { label: "Nothing", value: "nothing" }
        ]
        defaultValue: "players"
    }
    SelectionSetting {
        settingKey: "click"
        label: "A click"
        options: [
            { label: "Copies the address", value: "copy" },
            { label: "Opens its link", value: "open" },
            { label: "Does nothing", value: "nothing" }
        ]
        defaultValue: "copy"
    }
    SelectionSetting {
        settingKey: "order"
        label: "Order"
        options: [
            { label: "As in the list", value: "list" },
            { label: "Where somebody plays first", value: "busy" }
        ]
        defaultValue: "list"
    }
    SelectionSetting {
        settingKey: "every"
        label: "Look again every"
        options: [
            { label: "30 seconds", value: "30" },
            { label: "90 seconds", value: "90" },
            { label: "5 minutes", value: "300" }
        ]
        defaultValue: "90"
    }
    ToggleSetting {
        settingKey: "hideDown"
        label: "Hide servers that are down"
        defaultValue: false
    }
    ToggleSetting {
        settingKey: "showDisk"
        label: "Warn when a disk is almost full"
        description: "For servers with a login"
        defaultValue: true
    }
    ToggleSetting {
        settingKey: "showTitle"
        label: "Title"
        defaultValue: true
    }
    StringSetting {
        settingKey: "title"
        label: "Title text"
        description: "Empty: the name of the computer they are on"
        defaultValue: ""
    }
    StringSetting {
        settingKey: "icon"
        label: "Title symbol"
        description: "A name from fonts.google.com/icons"
        placeholder: "dns"
        defaultValue: ""
    }

    GlassSettings {}
}
