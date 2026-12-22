import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Modules.Plugins

// What every card starts from: Dux's widget, the glass, and coming and going softly.
DesktopPluginComponent {
    id: root

    default property alias contents: inner.data
    property bool shown: true
    // In Dux's edit mode every card is there to be moved, also one that has nothing to show right now.
    readonly property bool editing: DesktopWidgetRegistry?.editing ?? false
    readonly property bool showing: shown || editing
    property real padding: Theme.spacingM
    property alias glass: glass

    // Set by Dux.
    property var screen: null
    readonly property var panel: QsWindow.window
    readonly property string screenName: panel?.screen?.name ?? screen?.name ?? ""
    // Nothing needs to move when nobody can see it or during a game; what a card tells only waits while it is covered.
    readonly property bool still: Scene.of(screenName)?.still ?? false
    readonly property bool unseen: Scene.of(screenName)?.covered ?? false

    Item {
        id: card
        width: parent.width
        height: parent.height
        opacity: root.showing ? 1 : 0
        visible: opacity > 0
        scale: root.showing ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: Theme.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 320; easing.type: Easing.OutCubic } }

        Behind {
            anchors.fill: parent
            active: root.pluginData.behind ?? false
            screenName: root.screenName
            at: glass.at

            GlassCard {
                id: glass
                anchors.fill: parent
                mode: own.shown ? "none" : root.pluginData.background ?? "surface"
                tint: (root.pluginData.backgroundOpacity ?? 40) / 100
                transparency: (root.pluginData.transparency ?? 0) / 100
                screenName: root.screenName
                at: Place.onScreen(root, root.panel)
            }

            Look { id: own; card: root }
            Item {
                id: inner
                visible: !own.shown
                anchors.fill: parent
                anchors.margins: root.padding
            }
        }
    }
}
