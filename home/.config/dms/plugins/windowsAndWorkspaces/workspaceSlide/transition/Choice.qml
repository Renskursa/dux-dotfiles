import QtQuick
import Quickshell
import Quickshell.Io
import "../../../../widgets-shared"
import "../../../../widgets-shared/tools/Files.js" as Files
import "styles.js" as Styles

// The transitions there are, and which one the theme that is on has: the one you chose for it, or for every theme, or its own.
Item {
    id: root

    property var chosen: ({}) // { theme: name, "*": name }
    property string theme: ""
    property string title: ""
    property string own: ""   // what the theme names: "transition" in its theme.json, or else its window effect. One that it brings goes first
    property bool ready: false

    // By name, as in styles.js; those of themes with their shader
    readonly property var styles: Object.assign({}, Styles.styles, Themes.transitions)
    readonly property string picked: [chosen?.[theme || "none"], chosen?.["*"]].find(name => name in styles) ?? ""
    readonly property string usual: theme in Themes.transitions ? theme : own in styles ? own : "dissolve"
    readonly property string style: picked || usual
    // How that moves and is drawn. While the list changes, it may be one that has just gone.
    readonly property var look: styles[style] ?? styles.dissolve
    readonly property url shader: look.shader ? Files.url(look.shader) : Qt.resolvedUrl("shaders/" + (style in Styles.styles ? style : "dissolve") + ".frag.qsb")

    // A desktop without a theme has a place of its own.
    function having(theme: string, name: string): var {
        const all = Object.assign({}, chosen);
        if (name === "auto")
            delete all[theme || "none"];
        else
            all[theme || "none"] = name;
        return all;
    }

    function parse(text: string): var {
        try {
            return JSON.parse(text) ?? {};
        } catch (e) {
            return {};
        }
    }

    // From dux-theme
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/dux-theme.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const name = root.parse(text()).name ?? "";
            if (name === root.theme && root.ready)
                return;
            root.ready = false;
            root.theme = name;
            if (!name)
                root.take({});
        }
        onLoadFailed: root.take({})
    }
    FileView {
        path: root.theme ? Quickshell.env("HOME") + "/.local/share/dux-themes/" + root.theme + "/theme.json" : ""
        printErrors: false
        onLoaded: root.take(root.parse(text()))
        onLoadFailed: root.take({})
    }
    function take(about: var): void {
        title = about.title ?? "";
        own = [about.transition, about.effect].find(name => typeof name === "string") ?? "";
        ready = true;
    }
}
