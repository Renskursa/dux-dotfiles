import QtQuick
import qs.Common
import qs.Modules.Plugins
import "../../widgets-shared"
import "../addons"

// For the plugin: which widgets there are at all. For a widget on the desktop: which one it is, and the settings of that.
Column {
    id: root

    // Set by Dux.
    property var pluginService: null
    property var instanceData: null

    readonly property bool single: pluginService?.isDesktopInstance ?? false
    readonly property string kind: Widgets.kind(instanceData?.config?.widget ?? "")
    readonly property string file: Widgets.kinds[kind]?.cardSettings ?? ""

    width: parent?.width ?? 0
    spacing: Theme.spacingL

    Loader {
        width: parent.width
        active: root.pluginService !== null && !root.single
        visible: active
        sourceComponent: PartsSettings {
            whole: "ownCard"
            usual: true
            there: Object.keys(Widgets.kinds).filter(kind => Widgets.copies[Widgets.kinds[kind].name] === kind)
            pluginId: "ownCard.parts" // or Dux asks for screens, which each widget has for itself
            pluginService: root.pluginService
        }
    }
    Loader {
        width: parent.width
        active: root.single
        visible: active
        sourceComponent: PluginSettings {
            pluginId: "ownCard"
            pluginService: root.pluginService
            CodeSetting { settingKey: "widget"; kind: "widget" }
        }
    }
    Loader {
        id: own
        width: parent.width
        active: root.single
        visible: active
        source: root.file ? `${root.kind}/${root.file}` : "PlainSettings.qml"
        onLoaded: item.pluginService = Qt.binding(() => root.pluginService)
    }
    Connections {
        target: root.pluginService
        function onPluginDataChanged(): void {
            own.item?.reloadChildValues();
        }
    }
}
