import QtQuick
import qs.Common

// The theme's colours where Dux does not take them itself. matugen.toml is filled in with each theme; after.py does
// what a template cannot, once Dux has written all of its own.
Item {
    id: root

    // Set by Dux.
    property string pluginId: "duxColors"
    property var pluginService: null

    // fresh: the colours may have changed, so your own programs run as well.
    function after(fresh: bool): void {
        const script = Paths.strip(Qt.resolvedUrl("after.py"));
        Proc.runCommand("duxColors.after" + fresh, ["python3", "-I", script, ...(fresh ? ["--new"] : [])], (output, code) => {
            if (code !== 0)
                console.warn("duxColors: after.py ended with", code, output);
        }, 200, 120000);
    }

    // Dux does no theme run at all when nothing it knows of has changed.
    Component.onCompleted: after(true)

    Connections {
        target: Theme
        function onMatugenCompleted(mode: string, result: string): void {
            if (result !== "error")
                root.after(result === "success");
        }
    }
}
