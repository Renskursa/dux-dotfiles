import QtQuick
import qs.Services

// Shows the icons of ~/.local/share/icons/Dux-Apps. Choosing them in Dux's settings would change every other desktop as
// well; this only does it inside Dux. An icon set chosen in those settings goes first.
Item {
    id: root

    // Set by Dux.
    property string pluginId: "appIcons"
    property var pluginService: null

    property string icons: "Dux-Apps"

    function show(): void {
        if (icons && IconThemeService.systemProbedTheme !== icons)
            IconThemeService.systemProbedTheme = icons;
    }
    Component.onCompleted: show()
    Component.onDestruction: {
        icons = "";
        IconThemeService.systemProbedTheme = PortalService.systemIconTheme;
    }
    Connections {
        target: IconThemeService
        function onSystemProbedThemeChanged(): void { root.show(); }
    }
}
