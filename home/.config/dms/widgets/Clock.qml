import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins
import "../widgets-shared"
import "../widgets-shared/tools"
import "../widgets-shared/tools/Files.js" as Files

// A clock on the card that the other widgets use, or without one behind whoever is in the wallpaper.
// widget: clockCard
DesktopPluginComponent {
    id: root

    property real defaultWidth: 320
    property real defaultHeight: 124
    minWidth: 160
    minHeight: 72

    readonly property bool showWeather: (pluginData.showWeather ?? true) && SettingsData.weatherEnabled
    property bool weatherHeld: false

    // Dux sets these. On the lock screen the card is an item on a full screen page, not its own window.
    property var screen: null
    property var lockHost: null
    readonly property var panel: QsWindow.window
    property point lockedAt
    readonly property point at: lockScreen ? lockedAt : Place.onScreen(root, panel)

    // Dux only fetches the weather while something shows it.
    function holdWeather(hold: bool): void {
        if (hold === weatherHeld)
            return;
        weatherHeld = hold;
        if (hold)
            WeatherService.addRef();
        else
            WeatherService.removeRef();
    }
    onShowWeatherChanged: holdWeather(showWeather)
    Component.onCompleted: holdWeather(showWeather)
    Component.onDestruction: holdWeather(false)

    // Behind whoever is in the wallpaper, or over their head: it is part of the picture.
    Pinned { panel: root.lockScreen ? null : root.panel; scene: behind.scene }

    // What the faces show.
    readonly property date date: clock.date
    readonly property string hours: {
        const h = clock.date.getHours();
        const shown = SettingsData.use24HourClock ? h : (h % 12 || 12);
        return SettingsData.use24HourClock || SettingsData.padHours12Hour ? String(shown).padStart(2, "0") : String(shown);
    }
    readonly property string minutes: String(clock.date.getMinutes()).padStart(2, "0")
    readonly property string day: I18n.locale().standaloneDayName(clock.date.getDay(), Locale.LongFormat).toUpperCase()
    readonly property string below: {
        const parts = [];
        if (root.pluginData.showDate ?? true)
            parts.push(clock.date.toLocaleDateString(I18n.locale(), SettingsData.clockDateFormat || "ddd, MMM d"));
        if (root.showWeather && WeatherService?.weather?.available && WeatherService.currentTempText)
            parts.push(WeatherService.currentTempText(false));
        return parts.join(" · ");
    }
    // Without a card the colours have to stand out from the wallpaper itself.
    readonly property bool bare: glass.mode === "none" && Boolean(glass.scene?.info?.tone)
    readonly property color wall: Qt.hsla(0, 0, glass.tone, 1)
    readonly property color accent: bare && glass.contrast(glass.accent, wall) < 1.8 ? glass.accentContainer : glass.accent
    readonly property color light: Theme.isLightMode ? Theme.surface : Theme.surfaceText
    readonly property color text: !bare ? Theme.surfaceText : glass.contrast(light, wall) >= 3 ? light : glass.readableOn(wall)

    // For faces that go by what is in the wallpaper: the scene, where they are on the screen themselves, and the largest
    // of those in front, or null.
    readonly property var scene: behind.scene
    readonly property point origin: Qt.point(at.x + Theme.spacingL, at.y + Theme.spacingL)
    readonly property var subject: {
        const box = [...(scene?.subjects ?? [])].map(s => s.box).sort((a, b) => b[2] * b[3] - a[2] * a[3])[0];
        const f = scene?.frame;
        return box ? Qt.rect(f.x + box[0] * f.width - origin.x, f.y + box[1] * f.height - origin.y, box[2] * f.width, box[3] * f.height) : null;
    }
    // Another look is another file in faces/, named here, in the settings and in dux-layout.
    readonly property string faceName: ["Digits", "Stacked", "Day", "Dots", "Hands", "Words"].find(f => f.toLowerCase() === pluginData.face) ?? "Digits"
    // Whether a part of the face is on. Its first lines name them for the theme picker:  // part sun: Sun and moon
    function has(part: string): bool {
        return Scene.of(root.screen?.name ?? "", lockScreen)?.on((root.pluginData.face === "custom" ? root.pluginData.code : root.faceName) + "/" + part) ?? true;
    }
    // Seconds, for faces that move.
    property real time: 0
    Timer {
        interval: 33
        repeat: true
        running: (face?.moving ?? false) && !(root.scene?.still ?? false) && !Theme.reduceMotion
        onTriggered: root.time += 0.033
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Connections {
        target: SessionService
        function onSessionResumed() {
            clock.enabled = false;
            clock.enabled = true;
        }
    }

    GlassCard {
        id: glass
        anchors.fill: parent
        mode: root.pluginData.background ?? "surface"
        tint: (root.pluginData.backgroundOpacity ?? 40) / 100
        transparency: (root.pluginData.transparency ?? 0) / 100
        screenName: root.lockScreen ? "" : root.screen?.name ?? ""
        backdrop: root.lockHost?.backgroundItem ?? null
        at: root.at
    }

    // Your own code; read again whenever its file changes.
    FileView {
        readonly property string name: root.pluginData.face === "custom" ? root.pluginData.code ?? "" : ""
        path: name ? Quickshell.env("HOME") + "/.config/dms/clocks/" + name + ".qml" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onPathChanged: if (!path) custom.show("", "")
        onLoadFailed: custom.show("", "")
        onLoaded: custom.show(text(), Files.url(path))
    }

    // Made from the text itself: Qt does not notice new files, and keeps old ones.
    component Custom: Item {
        id: holder
        property var clock: root
        property bool front: false
        property Item made: null
        property string code: ""
        property string url: ""
        anchors.fill: parent
        anchors.margins: Theme.spacingL
        function show(text: string, address: string): void {
            made?.destroy();
            made = null;
            code = text;
            url = address;
            if (!text)
                return;
            try {
                const item = Qt.createQmlObject(text, holder, address);
                item.anchors.fill = holder;
                made = item;
            } catch (e) {
                console.warn("Clock:", e);
            }
        }
    }
    readonly property Item face: custom.made ?? look.item

    Behind {
        id: behind
        anchors.fill: parent
        active: root.pluginData.behind ?? false
        lockScreen: root.lockScreen
        screenName: root.screen?.name ?? ""
        at: root.at
        far: root.face?.far ?? false
        limit: root.face?.limit ?? 0.2
        empty: root.face?.visible === false // all of it stands in front

        Custom { id: custom }
        Loader {
            id: look
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            readonly property string file: custom.made ? "" : "../plugins/ownCard/clockCard/faces/" + root.faceName + ".qml"
            onFileChanged: setSource(file, { clock: root })
        }
    }
    // Code with twoSided is there once more, with front set, before whoever is in the wallpaper.
    Custom {
        readonly property Item other: custom.made
        front: true
        onOtherChanged: other?.twoSided ? show(custom.code, custom.url) : show("", "")
    }
}
