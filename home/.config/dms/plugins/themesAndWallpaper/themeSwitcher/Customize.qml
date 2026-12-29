import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import "../../../widgets-shared"
import "../../../widgets-shared/samples.js" as Samples

// How things look: the effects of the wallpaper, the weather in it, how workspaces change and the parts of the clock, for the
// theme in use or for all of them, code of your own and widgets of your own. What is on and where is in the settings of the plugins, everything else in Dux's own.
PanelWindow {
    id: root

    required property var daemon
    signal gone
    property bool everywhere: false // for all themes

    function on(effect: string): bool {
        return Scene.on(everywhere ? "" : scene?.wallpaper ?? "", effect);
    }

    readonly property var scene: Scene.of(screen?.name ?? "")
    readonly property var info: scene?.info ?? null
    readonly property var clock: SettingsData.desktopWidgetInstances.find(i => Widgets.of(i) === "clockCard" && i.enabled)?.config ?? {}
    readonly property bool sliding: ["windowsAndWorkspaces", "workspaceSlide"].every(id => SettingsData.getPluginSetting(id, "enabled", false))
    readonly property bool coded: clock.face === "custom"
    readonly property string face: coded ? clock.code : (clock.face ?? "digits").replace(/^./, c => c.toUpperCase())
    // [{ title, more: a file with other settings, rows: [{ effect, text, icon, preview: what shows it now }] }]
    readonly property var groups: [
        {
            title: "Wallpaper",
            rows: [
                (everywhere || info?.own || info?.subjects?.some(s => s.motion)) && { effect: "motion", text: everywhere || info.own ? "The picture moves" : "Breath, hair and cloth in the wind", icon: "air" },
                (everywhere || info?.specks) && { effect: "dust", text: !everywhere && info.own ? "What flies in the air" : "Drifting dust", icon: "grain" },
                (everywhere || info?.light) && { effect: "light", text: "Light follows the music", icon: "graphic_eq", preview: "beat" },
                (everywhere || info?.beam) && { effect: "beam", text: "Turning beam", icon: "flare" },
                (everywhere || info?.subjects?.some(s => s.moves[0] || s.moves[1])) && { effect: "depth", text: "Depth when the mouse moves", icon: "layers" }
            ]
        },
        {
            title: "Workspaces",
            more: sliding ? "../../windowsAndWorkspaces/workspaceSlide/Style.qml" : "",
            rows: [Niri.gapLayers && sliding && { effect: "workspaces", text: "Drawn as they change", icon: "swipe_vertical", preview: "transition" }]
        },
        {
            title: "Weather",
            rows: [
                { effect: "weather", text: !everywhere && info?.sky ? "Weather" : "Weather as it is outside", icon: "partly_cloudy_day" },
                ...(on("weather") ? [
                    { effect: "rain", text: "Rain and hail", icon: "rainy", preview: "rain" },
                    { effect: "snow", text: "Snow", icon: "weather_snowy", preview: "snow" },
                    { effect: "fog", text: "Fog", icon: "foggy", preview: "fog" },
                    { effect: "lightning", text: "Lightning", icon: "thunderstorm", preview: "thunder" },
                    { effect: "clouds", text: "Shadows of clouds", icon: "cloud", preview: "overcast" },
                    !everywhere && !info?.sky && !info?.specks && { effect: "dust", text: "Dust in the light", icon: "grain", preview: "clear" }
                ] : [])
            ]
        },
        { title: "Clock", rows: code.parts.map(p => ({ effect: face + "/" + p.id, text: p.text, icon: "schedule" })) }
    ].map(g => ({ title: g.title, more: g.more ?? "", rows: g.rows.filter(Boolean) })).filter(g => g.rows.length > 0 || g.more)

    // What can be changed: { text, icon, kind: of code, card: which kind of widget, id: of the widget, chosen: the name of the code }
    readonly property var drawn: [{ text: "Over the wallpaper", icon: "landscape", kind: "wallpaper", card: "", id: "", chosen: everywhere ? Scene.usual.code?.["*"] ?? "" : Scene.code(scene?.wallpaper ?? "") }]
    readonly property var widgets: SettingsData.desktopWidgetInstances.filter(i => i.widgetType === "ownCard").map(i => {
        const card = Widgets.of(i);
        return { text: i.config?.widget || i.name, icon: Widgets.kinds[card]?.icon ?? "widgets", kind: "widget", card: card, id: i.id, chosen: i.config?.widget ?? "", on: i.enabled };
    }).filter(w => !w.card || SettingsData.getPluginSetting(w.card, "enabled", true))
    property string written: "" // the one being changed: its kind and id
    readonly property var entry_: written === "widget" ? { text: "New widget", kind: "widget", card: "", id: "", chosen: "" } : [...drawn, ...widgets].find(d => d.kind + d.id === written) ?? null
    // A card has code for how it looks, and all that it is made of.
    readonly property bool twofold: entry_?.kind === "widget" && (entry_.card === "clockCard" || entry_.card in Samples.cards)
    property bool whole: false
    readonly property var code_: {
        if (!twofold || whole)
            return entry_ && Object.assign({}, entry_, { card: "" }); // which is only for looks
        const clock = entry_.card === "clockCard", config = SettingsData.getDesktopWidgetInstance(entry_.id)?.config ?? {};
        return Object.assign({}, entry_, { kind: clock ? "clock" : "card", card: clock ? "" : entry_.card, chosen: (clock ? config.face === "custom" && config.code : config.look) || "" });
    }
    onWrittenChanged: whole = false
    function pick(name: string): void {
        Widgets.refresh();
        if (code_.kind === "wallpaper")
            daemon.draw(everywhere ? "" : scene.wallpaper, name);
        else if (code_.kind === "widget" && !code_.id)
            name && create(name);
        else if (code_.kind === "widget" && !name && entry_.card) // what it was a copy of
            widgets.filter(w => w.chosen === code_.chosen).forEach(w => use(w.id, Widgets.kinds[entry_.card].name));
        else if (code_.kind === "widget" && !name) // its code is gone
            widgets.filter(w => w.chosen === code_.chosen).forEach(w => SettingsData.removeDesktopWidgetInstance(w.id));
        else if (code_.kind === "widget")
            use(code_.id, name);
        else
            SettingsData.updateDesktopWidgetInstanceConfig(code_.id, code_.kind === "card" ? { look: name } : name ? { face: "custom", code: name } : { face: "digits" });
    }

    function use(id: string, widget: string): void {
        SettingsData.updateDesktopWidgetInstance(id, { name: widget, config: Object.assign({}, SettingsData.getDesktopWidgetInstance(id).config, { widget: widget }) });
    }
    function create(name: string): void {
        const kind = Widgets.kind(name);
        if (kind && !SettingsData.getPluginSetting(kind, "enabled", true))
            daemon.pluginService.savePluginData(kind, "enabled", true);
        if (!daemon.pluginService.loadedPlugins?.ownCard)
            daemon.pluginService.enablePlugin("ownCard");
        const it = SettingsData.createDesktopWidgetInstance("ownCard", name, { widget: name, displayPreferences: [{ name: screen.name, model: screen.model }] });
        SessionData.updateDesktopWidgetInstancePosition(it.id, SettingsData.getScreenDisplayName(screen), Object.assign({ anchorX: undefined, anchorY: undefined }, free(...(Widgets.kinds[kind]?.size ?? [320, 200])))); // not from the middle, where Dux puts it
        written = "widget" + it.id;
    }
    // Where there is room between the other widgets and next to this panel, or else in the middle
    function free(w: int, h: int): var {
        const at = (anchor, offset, extent, size) => anchor === "center" ? (extent - size) / 2 + offset : anchor === "end" ? extent - size - offset : offset;
        const taken = SettingsData.desktopWidgetInstances.filter(i => i.enabled).map(i => SessionData.desktopWidgetInstancePositions[i.id]?.[SettingsData.getScreenDisplayName(screen)]).filter(p => p?.width)
            .map(p => [at(p.anchorX, p.x, screen.width, p.width), at(p.anchorY, p.y, screen.height, p.height), p.width, p.height]);
        const from = left ? width + 24 : 24, to = screen.width - (left ? 24 : width + 24) - w;
        for (let y = 72; y <= screen.height - 110 - h; y += 16)
            for (let x = from; x <= to; x += 16)
                if (taken.every(t => x + w + 14 <= t[0] || t[0] + t[2] + 14 <= x || y + h + 14 <= t[1] || t[1] + t[3] + 14 <= y))
                    return { x: x, y: y, width: w, height: h };
        return { x: Math.max(from, (from + to) / 2), y: (screen.height - h) / 2, width: w, height: h };
    }

    screen: daemon.stage
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    property bool left: false
    anchors { top: true; bottom: true; left: root.left; right: !root.left }
    implicitWidth: Math.min(code_ ? 760 : 420, screen?.width ?? 420)
    mask: Region { item: sheet }
    WlrLayershell.namespace: "dux-customize"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    Component.onDestruction: Scene.preview = "off"

    // A clock names its parts in its first lines:  // part sun: Sun and moon
    FileView {
        id: code
        property var parts: []
        path: Quickshell.env("HOME") + "/.config/dms/" + (root.coded ? "clocks/" : "plugins/ownCard/clockCard/faces/") + root.face + ".qml"
        printErrors: false
        onPathChanged: parts = []
        onLoaded: parts = text().split("\n").map(line => /^\/\/ part (\w+): (.+)$/.exec(line)).filter(Boolean).map(m => ({ id: m[1], text: m[2] }))
    }

    Rectangle {
        id: sheet
        x: root.left ? 16 : 0
        y: 60
        width: parent.width - 16
        height: root.code_ ? parent.height - 76 : Math.min(parent.height - 76, heading.height + reach.height + list.height + foot.height + 104)
        radius: Theme.cornerRadiusXL
        color: Theme.surfaceContainer
        focus: true
        Keys.onEscapePressed: root.code_ ? root.written = "" : root.daemon.tuning = false
        transform: Translate { x: (1 - sheet.opacity) * (root.left ? -60 : 60) }
        opacity: 0
        onOpacityChanged: if (opacity === 0 && !root.daemon.tuning) root.gone()
        Component.onCompleted: opacity = Qt.binding(() => root.daemon.tuning ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        Label {
            id: heading
            anchors { left: parent.left; right: side.left; top: parent.top; margins: 24 }
            text: root.code_ ? root.code_.text + (root.code_.kind === "wallpaper" ? ": your own code" : "") : root.daemon.themes.find(t => t.current)?.title ?? "This desktop"
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeXLarge * 1.5
            font.variableAxes: ({ "wght": 700, "wdth": 25, "ROND": 100, "GRAD": 100 })
        }
        DActionButton {
            id: side
            anchors { right: parent.right; rightMargin: 18; verticalCenter: heading.verticalCenter }
            iconName: root.left ? "right_panel_open" : "left_panel_open"
            tooltipText: "To the other side"
            buttonSize: 40
            onClicked: root.left = !root.left
        }

        DButtonGroup {
            id: reach
            visible: !root.code_ || root.code_.kind === "wallpaper"
            anchors { left: parent.left; right: parent.right; top: heading.bottom; margins: 24; topMargin: 16 }
            fillWidth: true
            model: ["This theme", "All themes"]
            currentIndex: root.everywhere ? 1 : 0
            onSelectionChanged: (index, selected) => {
                if (selected)
                    root.everywhere = index === 1;
            }
        }

        DButtonGroup {
            id: much
            visible: root.twofold
            anchors.fill: reach
            fillWidth: true
            model: ["How it looks", "All of its code"]
            currentIndex: root.whole ? 1 : 0
            onSelectionChanged: (index, selected) => {
                if (!selected || root.whole === (index === 1))
                    return;
                writing.again = true; // or it would keep what is typed
                root.whole = index === 1;
                writing.again = false;
            }
        }

        DFlickable {
            visible: !root.code_
            anchors { left: parent.left; right: parent.right; top: reach.bottom; bottom: foot.top; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 16 }
            contentHeight: list.height
            clip: true
            Column {
                id: list
                width: parent.width
                Repeater {
                    model: root.groups.length
                    Column {
                        id: group
                        required property int index
                        readonly property var it: root.groups[index] ?? null
                        width: parent.width
                        Label { text: group.it?.title ?? ""; topPadding: 14; bottomPadding: 4; color: Theme.primary; font.weight: Font.DemiBold }
                        Repeater {
                            model: group.it?.rows.length ?? 0
                            Row {
                                id: row
                                required property int index
                                readonly property var it: group.it?.rows[index] ?? null
                                readonly property bool on: root.on(it?.effect ?? "")
                                width: parent.width
                                height: 46
                                spacing: 12
                                Icon { anchors.verticalCenter: parent.verticalCenter; name: row.it?.icon ?? ""; size: 22; color: Theme.surfaceVariantText }
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 22 - eye.width - toggle.width - 3 * parent.spacing
                                    text: row.it?.text ?? ""
                                    elide: Text.ElideRight
                                }
                                // Shows it, whatever the weather or the music is.
                                DActionButton {
                                    id: eye
                                    readonly property string what: row.it?.preview ?? ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    opacity: what && row.on ? 1 : 0
                                    enabled: opacity > 0
                                    iconName: "visibility"
                                    iconColor: Scene.preview === what ? Theme.primary : Theme.surfaceVariantText
                                    tooltipText: "Show it now"
                                    buttonSize: 36
                                    onClicked: Scene.preview = Scene.preview === what ? "off" : what
                                }
                                DToggle {
                                    id: toggle
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: row.on
                                    onToggled: on => root.daemon.choose(root.everywhere ? "" : root.scene.wallpaper, row.it.effect, on)
                                }
                            }
                        }
                        Loader {
                            width: parent.width
                            active: group.it?.more ?? false
                            source: active ? group.it.more : ""
                            onLoaded: {
                                item.pluginService = root.daemon.pluginService;
                                item.everywhere = Qt.binding(() => root.everywhere);
                            }
                        }
                    }
                }
                Label { text: "Widgets and your own code"; topPadding: 14; bottomPadding: 4; color: Theme.primary; font.weight: Font.DemiBold }
                Repeater {
                    model: root.drawn.length + root.widgets.length
                    Item {
                        id: entry
                        required property int index
                        readonly property var it: root.drawn[index] ?? root.widgets[index - root.drawn.length] ?? null
                        width: parent.width
                        height: 46
                        Icon { id: sign; anchors.verticalCenter: parent.verticalCenter; name: entry.it?.icon ?? ""; size: 22; color: Theme.surfaceVariantText }
                        Label { id: what; anchors { left: sign.right; leftMargin: 12; verticalCenter: parent.verticalCenter } text: entry.it?.text ?? "" }
                        Label {
                            visible: !toggle_.visible
                            anchors { left: what.right; right: pen.left; margins: 12; verticalCenter: parent.verticalCenter }
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            text: entry.it?.chosen ?? ""
                            color: Theme.surfaceVariantText
                        }
                        DActionButton {
                            id: pen
                            anchors { right: toggle_.visible ? toggle_.left : parent.right; rightMargin: toggle_.visible ? 12 : 0; verticalCenter: parent.verticalCenter }
                            iconName: "code"
                            tooltipText: "Write it"
                            buttonSize: 36
                            onClicked: root.written = entry.it.kind + entry.it.id
                        }
                        DToggle {
                            id: toggle_
                            visible: entry.it?.kind === "widget"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            checked: entry.it?.on ?? false
                            onToggled: on => SettingsData.updateDesktopWidgetInstance(entry.it.id, { enabled: on })
                        }
                    }
                }
            }
        }

        Loader {
            id: writing
            property bool again: false
            active: root.code_ !== null && !again
            anchors { left: parent.left; right: parent.right; top: reach.visible || much.visible ? reach.bottom : heading.bottom; bottom: foot.top; margins: 24; bottomMargin: 16 }
            sourceComponent: CodeEditor {
                kind: root.code_?.kind ?? "clock"
                card: root.code_?.card ?? ""
                chosen: root.code_?.chosen ?? ""
                room: writing.height - 170
                onPicked: name => root.pick(name)
            }
        }

        Flow {
            id: foot
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24 }
            spacing: 8
            DButton { text: root.code_ ? "Back" : "Done"; onClicked: root.code_ ? root.written = "" : root.daemon.tuning = false }
            DButton {
                visible: !root.code_ && "ownCard" in (root.daemon.pluginService?.availablePlugins ?? {})
                text: "New widget"
                iconName: "add"
                variant: "tonal"
                onClicked: root.written = "widget"
            }
            DButton {
                visible: root.entry_?.kind === "widget" && root.entry_.id !== ""
                text: "Move or resize"
                variant: "tonal"
                onClicked: {
                    root.daemon.tuning = false;
                    DesktopWidgetRegistry.startEditing(root.screen, false);
                }
            }
            DButton {
                visible: !root.code_ && root.scene?.trust === "no"
                text: "Let its code run"
                variant: "text"
                onClicked: root.daemon.allow(root.scene.folder, true)
            }
            DButton {
                visible: !root.code_ && !root.everywhere && Object.keys(Scene.chosen[root.scene?.wallpaper] ?? {}).length > 0
                text: "Reset"
                variant: "text"
                onClicked: root.daemon.choose(root.scene.wallpaper, "", false)
            }
        }
    }
}
