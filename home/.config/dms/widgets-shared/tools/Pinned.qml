import QtQuick
import Quickshell.Wayland
import qs.Common
import ".."

// Keeps a desktop widget that belongs to the picture with it while workspaces change, as "Calm workspaces" does with the
// wallpaper: its niri.kdl names the widget as well. niri pins only what is in the lowest layer, stacks that by age and gives
// it no mouse. So the window goes down there once the scene is shown, and is made anew to come out above it.
Item {
    id: root

    property var panel: null // the widget's window
    property var behind: null // its Behind
    readonly property var scene: behind?.scene ?? null
    // Down there it is below every other widget, so not when it belongs above one that it overlaps.
    readonly property bool raised: Scene.widgets.some(w => w && w !== behind && !w.lockScreen && behind && w.zIndex < behind.zIndex && behind.over(w))
    readonly property bool wanted: !raised && (scene?.inLayers ?? false) && scene.shown && ["windowsAndWorkspaces", "calmWorkspaces"].every(id => SettingsData.getPluginSetting(id, "enabled", false))
        && (panel?.WlrLayershell?.namespace ?? "").startsWith("dms:desktop-widget:ownCard:dw_clockcard_") // in Dux's edit mode it is in another one
    property bool pinned: false
    property bool renewing: false

    onWantedChanged: {
        pinned = false;
        if (wanted)
            later.restart();
        else
            later.stop();
    }
    // Dux's edit mode takes the widget away and leaves its window, which another one then gets.
    Component.onDestruction: {
        renewing = false;
        pinned = false;
    }
    Timer {
        id: later
        interval: 500
        onTriggered: {
            root.renewing = true;
            root.pinned = true;
            Qt.callLater(() => root.renewing = false);
        }
    }
    Binding { target: root.panel?.WlrLayershell ?? null; property: "layer"; value: WlrLayer.Background; when: root.pinned }
    Binding { target: root.panel; property: "visible"; value: false; when: root.renewing }
}
