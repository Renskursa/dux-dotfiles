import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// The keyboard takes the theme's main colour, unless another program wants it: light.py sees to that, and sleeps in
// between. Its brightness stays with the brightness keys.
//   dms ipc call keyboardLight status     who has it: theme, a program, or left (a command set its colour)
//   dms ipc call keyboardLight take       back to the theme's colour
Item {
    id: root

    // Set by Dux.
    property string pluginId: "keyboardLight"
    property var pluginService: null

    readonly property string file: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/keyboardLight.json"
    property int revision: 0
    readonly property bool smooth: {
        revision;
        return pluginService?.loadPluginData?.(pluginId, "smooth", true) ?? true;
    }
    // Until Dux has read the theme's colours, it has others that would flash by.
    readonly property bool ready: Theme.currentTheme !== Theme.dynamic || !!Theme.matugenColors?.colors
    readonly property string wanted: ready ? Theme.primary + (smooth ? " smooth" : " rough") : ""
    property string holder: "nobody"
    property string trouble: ""

    function tell(line: string): void {
        if (line && light.running)
            light.write(line + "\n");
    }

    onWantedChanged: later.restart()

    Connections {
        target: root.pluginService
        ignoreUnknownSignals: true
        function onPluginDataChanged(changed) {
            if (changed === root.pluginId)
                root.revision++;
        }
    }

    // A theme's colours may arrive in more than one step.
    Timer {
        id: later
        interval: 300
        onTriggered: root.tell(root.wanted)
    }

    Process {
        id: light
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Paths.strip(Qt.resolvedUrl("light.py"))]
        onStarted: later.restart()
        onExited: code => {
            root.holder = "nobody";
            if (code !== 0)
                ToastService.showWarning("Keyboard light", root.trouble);
        }
        stdout: SplitParser {
            onRead: line => root.holder = line
        }
        stderr: SplitParser {
            onRead: line => {
                root.trouble = line;
                console.warn("keyboardLight:", line);
            }
        }
    }

    // The keyboard may forget its colour while the laptop sleeps.
    Connections {
        target: SessionService
        function onSessionResumed() {
            root.tell("again");
        }
    }

    // Switched off, not merely closed with Dux: then it starts afresh the next time.
    Component.onDestruction: {
        if (!SettingsData.getPluginSetting(pluginId, "enabled", false))
            Quickshell.execDetached(["rm", "-f", file]);
    }

    IpcHandler {
        target: "keyboardLight"

        function status(): string {
            return root.holder;
        }
        function take(): string {
            root.tell("take");
            return light.running ? "theme" : "nobody";
        }
    }
}
