import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

// Everything that OpenRGB can light takes the theme's colours, and so does the keyboard of ASUS TUF laptops without
// OpenRGB: lights.py does that, and sleeps in between. Brightness keys keep working.
//   dms ipc call rgbLights status    the lights it found, and who has them
//   dms ipc call rgbLights take      back to the theme's colours, after another program changed them
Item {
    id: root

    // Set by Dux.
    property string pluginId: "rgbLights"
    property var pluginService: null

    property int revision: 0
    // Until Dux has read the theme's colours, it has others that would flash by.
    readonly property bool ready: Theme.currentTheme !== Theme.dynamic || !!Theme.matugenColors?.colors
    readonly property string wanted: {
        revision;
        const get = (key, other) => pluginService?.loadPluginData?.(pluginId, key, other) ?? other;
        return ready && pluginService ? JSON.stringify({
            colours: [Theme.primary, Theme.secondary, Theme.tertiary ?? Theme.primary].map(c => String(c)),
            spread: get("spread", false),
            smooth: get("smooth", true),
            brightness: get("brightness", 100),
            off: get("off", []),
            server: get("server", ""),
            start: get("start", true)
        }) : "";
    }
    property var found: ({ state: "starting", lights: [] })
    property string trouble: ""

    function tell(line: string): void {
        if (line && lights.running)
            lights.write(line + "\n");
    }

    onWantedChanged: later.restart()
    onFoundChanged: pluginService?.setGlobalVar?.(pluginId, "found", found)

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
        id: lights
        running: true
        stdinEnabled: true
        command: ["python3", "-I", Paths.strip(Qt.resolvedUrl("lights.py"))]
        onStarted: later.restart()
        onExited: code => {
            root.found = { state: root.trouble || "stopped", lights: [] };
            if (code !== 0)
                ToastService.showWarning("RGB lights", root.trouble);
        }
        stdout: SplitParser {
            onRead: line => root.found = JSON.parse(line)
        }
        stderr: SplitParser {
            onRead: line => {
                root.trouble = line;
                console.warn("rgbLights:", line);
            }
        }
    }

    // Lights may forget their colour while the computer sleeps, and some are slow to wake up.
    Connections {
        target: SessionService
        function onSessionResumed() {
            root.tell("again");
            awake.restart();
        }
    }
    Timer {
        id: awake
        interval: 5000
        onTriggered: root.tell("again")
    }

    // Switched off, not merely closed with Dux: then the server that lights.py started goes too.
    Component.onDestruction: {
        if (!SettingsData.getPluginSetting(pluginId, "enabled", false))
            Quickshell.execDetached(["sh", "-c", "rm -f \"${XDG_RUNTIME_DIR:-/tmp}/rgbLights.json\"; systemctl --user --quiet stop dux-openrgb.service"]);
    }

    IpcHandler {
        target: "rgbLights"

        function status(): string {
            return [root.found.state, ...root.found.lights.map(l => l.id + (l.note ? ": " + l.note : ""))].join("\n");
        }
        function take(): string {
            root.tell("take");
            return root.found.state;
        }
    }
}
