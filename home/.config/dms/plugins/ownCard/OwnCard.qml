import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import "../../widgets-shared"
import "../../widgets-shared/tools/Files.js" as Files

// Every widget on the desktop: ~/.config/dms/widgets/<widget>.qml, named by its setting "widget", or one that a theme brings. Code that starts with CardBase or
// DesktopPluginComponent is a whole card and gets all that Dux gives a plugin; anything else is put on a plain one (Plain.qml).
Item {
    id: root

    // Set by Dux.
    property var pluginService: null
    property string instanceId: ""
    property var instanceData: null
    property bool lockScreen: false
    property var lockHost: null
    property var screen: null
    property real widgetWidth: 200
    property real widgetHeight: 200
    property var requestResize: null
    property var clearResize: null
    // Where it is on the lock screen, which is one page with all widgets
    readonly property point lockedAt: Qt.point(parent?.parent?.x ?? 0, parent?.parent?.y ?? 0)

    // Asked by Dux.
    readonly property Item card: whole.item ?? plain.item
    readonly property real defaultWidth: card?.defaultWidth ?? 320
    readonly property real defaultHeight: card?.defaultHeight ?? 200
    readonly property real minWidth: card?.minWidth ?? 60
    readonly property real minHeight: card?.minHeight ?? 40
    readonly property bool acceptsKeyboardFocus: card?.acceptsKeyboardFocus ?? false

    readonly property string widget: instanceData?.config?.widget ?? ""
    property string text: ""
    readonly property string kind: /^\/\/ widget: (\w+)$/m.exec(text)?.[1] ?? Widgets.kind(widget)
    // Switched off for good in the settings of this plugin
    readonly property bool off: kind !== "" && !SettingsData.getPluginSetting(kind, "enabled", true)
    readonly property bool complete: /^(CardBase|DesktopPluginComponent) \{/m.test(text)

    FileView {
        id: file
        path: root.widget && !root.widget.includes("/") ? Themes.widget(root.instanceData.config.look ?? "", root.widget) : ""
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onPathChanged: if (!path) root.text = ""
        onLoaded: root.text = text()
        onLoadFailed: root.text = ""
    }
    readonly property string drawn: complete && !off ? text : ""
    onDrawnChanged: whole.draw(drawn, file.path)
    Code {
        id: whole
        anchors.fill: parent
        onItemChanged: root.hand(item)
        onProblemChanged: if (problem) console.warn(file.path, problem)
    }
    Loader {
        id: plain
        anchors.fill: parent
        active: root.instanceData !== null && !root.off && (!root.complete || whole.problem !== "")
        source: "Plain.qml"
        onLoaded: {
            item.problem = Qt.binding(() => whole.problem);
            root.hand(item);
        }
    }

    function hand(card: Item): void {
        if (!card)
            return;
        for (const name of ["instanceId", "instanceData", "lockScreen", "lockHost", "screen", "widgetWidth", "widgetHeight", "requestResize", "clearResize", "lockedAt"])
            if (name in card)
                card[name] = Qt.binding(() => root[name]);
        card.pluginId = kind || "ownCard";
        card.pluginService = pluginService;
    }

    // Or its empty window would still take the clicks.
    readonly property var panel: lockScreen ? null : QsWindow.window
    Binding {
        target: root.panel
        property: "visible"
        value: false
        when: root.off && (root.panel?.WlrLayershell?.namespace ?? "").startsWith("dms:desktop-widget:")
    }
}
