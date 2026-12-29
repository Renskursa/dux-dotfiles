import QtQuick
import Qt.labs.folderlistmodel
import qs.Common
import qs.Services
import qs.Modules.Plugins

// A switch for each part of a plugin (PartsDaemon.qml), with the part's own settings below it.
PluginSettings {
    id: root

    property string whole: pluginId
    readonly property var parts: PluginService.availablePlugins[whole]?.parts ?? {}
    property bool usual: false // whether a part is on until it is switched off
    property var there: Object.keys(parts).filter(part => folders.count > 0 && folders.indexOf(folders.folder + "/" + part) >= 0) // what is installed
    FolderListModel {
        id: folders
        folder: Paths.toFileUrl(PluginService.getPluginPath(root.whole))
        showFiles: false
    }

    Column {
        width: parent.width
        spacing: Theme.spacingL

        Repeater {
            model: root.there
            Column {
                id: part
                required property string modelData
                readonly property var about: root.parts[modelData]
                width: parent.width
                spacing: Theme.spacingM

                PluginSettings {
                    width: parent.width
                    pluginId: part.modelData
                    pluginService: root.pluginService
                    ToggleSetting {
                        id: on
                        settingKey: "enabled"
                        defaultValue: root.usual
                        label: part.about.name
                        description: part.about.description
                    }
                }
                Loader {
                    x: Theme.spacingL
                    width: parent.width - x
                    active: on.value && !!part.about.settings
                    visible: active
                    source: active ? Paths.toFileUrl(`${PluginService.getPluginPath(root.whole)}/${part.modelData}/${part.about.settings}`) : ""
                    onLoaded: item.pluginService = root.pluginService
                }
            }
        }
    }
}
