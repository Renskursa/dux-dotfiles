pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services

// The widgets that the plugin ownCard draws: ~/.config/dms/widgets/<name>.qml. Those that came with the dotfiles, and copies of
// them, are of a kind, such as mediaCard: plugin.json tells about it, and a line "// widget: mediaCard" in the file names it.
Singleton {
    id: root

    readonly property string folder: Quickshell.env("HOME") + "/.config/dms/widgets"
    readonly property var kinds: PluginService.availablePlugins.ownCard?.parts ?? {}
    property var copies: ({})

    function kind(name: string): string {
        return Object.keys(kinds).find(id => kinds[id].name === name) ?? copies[name] ?? "";
    }
    // Of a widget on the desktop, as Dux keeps it
    function of(instance: var): string {
        return instance.widgetType === "ownCard" ? kind(instance.config?.widget ?? "") : "";
    }
    function refresh(): void {
        list.running = true;
    }
    Process {
        id: list
        running: true
        command: ["sh", "-c", 'cd "$0" && grep -Hm1 "^// widget: " -- *.qml', root.folder]
        stdout: StdioCollector {
            onStreamFinished: root.copies = text.split("\n").map(l => /^(.+)\.qml:\/\/ widget: (\w+)$/.exec(l)).filter(Boolean).reduce((all, m) => Object.assign(all, { [m[1]]: m[2] }), {})
        }
    }
}
