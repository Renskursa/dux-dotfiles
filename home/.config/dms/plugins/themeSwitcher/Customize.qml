import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import "../../widgets-shared"

// Switches for the effects that the theme in use has: those of its wallpaper, the weather in it and the parts of its clock.
// They count for its wallpaper only. Everything else is in Dux's own settings.
PanelWindow {
    id: root

    required property var daemon
    signal gone

    readonly property var scene: Scene.of(screen?.name ?? "")
    readonly property var info: scene?.info ?? null
    readonly property var clock: SettingsData.desktopWidgetInstances.find(i => i.widgetType === "clockCard" && i.enabled)?.config ?? {}
    readonly property bool coded: clock.face === "custom"
    readonly property string face: coded ? clock.code : (clock.face ?? "digits").replace(/^./, c => c.toUpperCase())
    // [{ title, rows: [{ effect, text, icon, preview: what shows it now }] }]
    readonly property var groups: [
        {
            title: "Wallpaper",
            rows: [
                (info?.own || info?.subjects?.some(s => s.motion)) && { effect: "motion", text: info.own ? "The picture moves" : "Breath, hair and cloth in the wind", icon: "air" },
                info?.specks && { effect: "dust", text: info.own ? "What flies in the air" : "Drifting dust", icon: "grain" },
                info?.light && { effect: "light", text: "Light follows the music", icon: "graphic_eq", preview: "beat" },
                info?.beam && { effect: "beam", text: "Turning beam", icon: "flare" },
                info?.subjects?.some(s => s.moves[0] || s.moves[1]) && { effect: "depth", text: "Depth when the mouse moves", icon: "layers" },
                (info?.subjects?.length || info?.far) && { effect: "behind", text: "Clock and cards stand behind", icon: "flip_to_back" }
            ]
        },
        {
            title: "Workspaces",
            rows: [Niri.gapLayers && SettingsData.getPluginSetting("workspaceSlide", "enabled", false) && { effect: "workspaces", text: "Drawn as they change", icon: "swipe_vertical", preview: "transition" }]
        },
        {
            title: "Weather",
            rows: [
                { effect: "weather", text: info?.sky ? "Weather" : "Weather as it is outside", icon: "partly_cloudy_day" },
                ...(scene?.on("weather") ?? false ? [
                    { effect: "rain", text: "Rain and hail", icon: "rainy", preview: "rain" },
                    { effect: "snow", text: "Snow", icon: "weather_snowy", preview: "snow" },
                    { effect: "fog", text: "Fog", icon: "foggy", preview: "fog" },
                    { effect: "lightning", text: "Lightning", icon: "thunderstorm", preview: "thunder" },
                    { effect: "clouds", text: "Shadows of clouds", icon: "cloud", preview: "overcast" },
                    !info?.sky && !info?.specks && { effect: "dust", text: "Dust in the light", icon: "grain", preview: "clear" }
                ] : [])
            ]
        },
        { title: "Clock", rows: code.parts.map(p => ({ effect: face + "/" + p.id, text: p.text, icon: "schedule" })) }
    ].map(g => ({ title: g.title, rows: g.rows.filter(Boolean) })).filter(g => g.rows.length > 0)

    screen: daemon.stage
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    property bool left: false
    anchors { top: true; bottom: true; left: root.left; right: !root.left }
    implicitWidth: Math.min(420, screen?.width ?? 420)
    mask: Region { item: sheet }
    WlrLayershell.namespace: "dux-customize"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    Component.onDestruction: Scene.preview = "off"

    // A clock names its parts in its first lines:  // part sun: Sun and moon
    FileView {
        id: code
        property var parts: []
        path: Quickshell.env("HOME") + "/.config/dms/" + (root.coded ? "clocks/" : "plugins/clockCard/faces/") + root.face + ".qml"
        printErrors: false
        onPathChanged: parts = []
        onLoaded: parts = text().split("\n").map(line => /^\/\/ part (\w+): (.+)$/.exec(line)).filter(Boolean).map(m => ({ id: m[1], text: m[2] }))
    }

    Rectangle {
        id: sheet
        x: root.left ? 16 : 0
        y: 60
        width: parent.width - 16
        height: Math.min(parent.height - 76, heading.height + list.height + foot.height + 88)
        radius: Theme.cornerRadiusXL
        color: Theme.surfaceContainer
        focus: true
        Keys.onEscapePressed: root.daemon.tuning = false
        transform: Translate { x: (1 - sheet.opacity) * (root.left ? -60 : 60) }
        opacity: 0
        onOpacityChanged: if (opacity === 0 && !root.daemon.tuning) root.gone()
        Component.onCompleted: opacity = Qt.binding(() => root.daemon.tuning ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        Label {
            id: heading
            anchors { left: parent.left; right: side.left; top: parent.top; margins: 24 }
            text: root.daemon.themes.find(t => t.current)?.title ?? "This desktop"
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

        DFlickable {
            anchors { left: parent.left; right: parent.right; top: heading.bottom; bottom: foot.top; leftMargin: 24; rightMargin: 24; topMargin: 8; bottomMargin: 16 }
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
                                readonly property bool on: root.scene?.on(it?.effect ?? "") ?? false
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
                                    onToggled: on => root.daemon.choose(root.scene.wallpaper, row.it.effect, on)
                                }
                            }
                        }
                    }
                }
            }
        }

        Row {
            id: foot
            anchors { left: parent.left; bottom: parent.bottom; margins: 24 }
            spacing: 8
            DButton { text: "Done"; onClicked: root.daemon.tuning = false }
            DButton {
                visible: Boolean(Scene.chosen[root.scene?.wallpaper])
                text: "Reset"
                variant: "text"
                onClicked: root.daemon.choose(root.scene.wallpaper, "", false)
            }
        }
    }
}
