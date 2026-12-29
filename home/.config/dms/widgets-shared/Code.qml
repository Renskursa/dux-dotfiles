import QtQuick
import Quickshell.Io
import "tools/Files.js" as Files

// Draws what is in a QML file, and again each time the file changes. Made from its text, as Qt does not find a file that is
// new in a folder it knows. What the code asks for as required it gets from here.
Item {
    id: root

    property string path: ""
    property var card: null
    property var scene: null
    property var clock: null
    property Item item: null
    property string problem: "" // with the lines where it is

    function draw(text: string, path: string): void {
        item?.destroy();
        item = null;
        problem = "";
        if (!text)
            return;
        try {
            const made = Qt.createQmlObject(text.replace(/\brequired (property var (card|scene))\b/, "$1: parent?.$2 ?? null"), root, Files.url(path));
            made.anchors.fill = root;
            item = made;
        } catch (e) {
            problem = e.qmlErrors?.map(p => `Line ${p.lineNumber}: ${p.message}`).join("\n") ?? String(e);
        }
    }

    onPathChanged: if (!path) draw("", "")
    FileView {
        path: root.path
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.draw(text(), root.path);
            if (root.problem)
                console.warn(root.path, root.problem);
        }
        onLoadFailed: root.draw("", "")
    }
}
