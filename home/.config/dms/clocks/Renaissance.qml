import QtQuick
import qs.Common
import qs.Services
import "../looks/Renaissance"

// A gilded astrolabe: the hours, and the sun and the moon where they are in the zodiac. The sea shows through its glass.
// instead: hands
// part zodiac: Sun and moon
// part ribbon: Date on a ribbon
// part latin: Date in Latin
Item {
    id: root
    property var clock: parent.clock
    readonly property real limit: 0.6

    Astrolabe {
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)
        date: root.clock.date
        zodiac: root.clock.has("zodiac")
        ribbon: root.clock.has("ribbon")
        latin: root.clock.has("latin")
        plain: root.clock.date.toLocaleDateString(I18n.locale(), "dddd d. MMMM")
        note: root.clock.showWeather && WeatherService?.weather?.available ? WeatherService.currentTempText?.(false) ?? "" : ""
    }
}
