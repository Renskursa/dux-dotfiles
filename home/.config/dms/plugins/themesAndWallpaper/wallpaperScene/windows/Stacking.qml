import QtQuick
import Quickshell
import qs.Common
import qs.Services

// Keeps our windows above those of Dux. niri stacks what is pinned behind the workspaces by age, so a wallpaper that Dux
// makes anew, as after plugging in a screen, would cover the scene. Ours are to hide while "renewing", and return on top.
Scope {
    id: root

    property var above: ({}) // { namespace of ours: the one of Dux it belongs above }
    property bool renewing: false

    function check(): void {
        if (!CompositorService.isNiri)
            return;
        timer.left = 3; // Dux shows its wallpaper only once the picture has loaded
        timer.restart();
    }
    function covered(layers: var): bool {
        return Quickshell.screens.some(screen => {
            const names = layers.filter(l => l.output === screen.name).map(l => l.namespace);
            return Object.entries(above).some(([ours, theirs]) => names.includes(ours) && names.lastIndexOf(theirs) > names.indexOf(ours));
        });
    }

    Component.onCompleted: check()

    Timer {
        id: timer
        property int left: 0
        interval: 2000
        repeat: true
        onTriggered: {
            if (--left <= 0)
                stop();
            Proc.runCommand("wallpaperScene.stacking", ["niri", "msg", "-j", "layers"], (output, code) => {
                if (code !== 0 || !root.covered(JSON.parse(output)))
                    return;
                root.renewing = true;
                Qt.callLater(() => root.renewing = false);
            }, 0);
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.check();
        }
    }
    Connections {
        target: IdleService
        function onIsShellLockedChanged() {
            if (!IdleService.isShellLocked)
                root.check();
        }
    }
}
