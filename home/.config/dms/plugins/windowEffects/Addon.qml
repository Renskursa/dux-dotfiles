import QtQuick
import Quickshell
import qs.Common

// The Add-ons plugin fills in matugen.toml. Its template is put together anew each time Dux starts, so that a changed
// effect file counts.
Item {
    // Set by Dux.
    property string pluginId
    property var pluginService: null

    Component.onCompleted: Proc.runCommand("windowEffects.compose", [Quickshell.env("HOME") + "/.local/bin/dux-effect", "refresh"], (output, code) => {
        if (code !== 0)
            console.warn("windowEffects:", output);
    }, 0)
}
