import QtQuick
import qs.Services
import "skies.js" as Skies

// The weather outside, from Dux's own weather: one of the kinds in skies.js, or "" when it is not known.
Item {
    readonly property var now: WeatherService.weather ?? null
    readonly property bool known: now?.available ?? false
    // In km/h. Dux gives a number, or text with a unit.
    readonly property real wind: {
        const text = String(now?.wind ?? "");
        const value = parseFloat(text.replace(",", "."));
        return !isFinite(value) ? 0 : /m\/s/.test(text) ? value * 3.6 : /mph/.test(text) ? value * 1.609 : value;
    }
    readonly property bool day: now?.isDay ?? true
    readonly property string kind: known ? Skies.kindOf(Number(now.wCode ?? -1), wind) : ""

    // Dux only fetches the weather while something shows it.
    Component.onCompleted: WeatherService.addRef()
    Component.onDestruction: WeatherService.removeRef()
}
