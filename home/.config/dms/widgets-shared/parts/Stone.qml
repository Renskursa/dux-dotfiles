import QtQuick
import qs.Common

// A slab of rough stone in the theme's colours, with worn edges that catch the light from above. Drawn once.
Canvas {
    id: root

    readonly property color base: Theme.surfaceContainer
    onBaseChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint() // one that is hidden is not drawn

    onPaint: {
        const c = getContext("2d"), w = width, h = height;
        // The same stone every time.
        let seed = 7;
        const random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
        const shade = (colour, by) => by > 1 ? Qt.lighter(colour, by) : Qt.darker(colour, 1 / by);
        c.reset();
        c.fillStyle = base;
        c.fillRect(0, 0, w, h);
        // Broad stains, then grain.
        for (let i = 0; i < w * h / 900; i++) {
            const x = random() * w, y = random() * h, size = 12 + random() * 46;
            const stain = c.createRadialGradient(x, y, 0, x, y, size);
            const tone = random() < 0.5 ? "#000000" : "#fff0d0";
            stain.addColorStop(0, Qt.alpha(tone, 0.045));
            stain.addColorStop(1, Qt.alpha(tone, 0));
            c.fillStyle = stain;
            c.fillRect(x - size, y - size, size * 2, size * 2);
        }
        for (let i = 0; i < w * h / 26; i++) {
            c.fillStyle = Qt.alpha(random() < 0.55 ? "#000000" : "#ffe9c4", 0.03 + random() * 0.06);
            c.fillRect(Math.floor(random() * w / 2) * 2, Math.floor(random() * h / 2) * 2, 2 + 2 * Math.floor(random() * 2), 2);
        }
        // The rim: raised, with a groove inside it.
        const rim = (at, size, top, bottom) => {
            c.fillStyle = top;
            c.fillRect(at, at, w - 2 * at, size);
            c.fillRect(at, at, size, h - 2 * at);
            c.fillStyle = bottom;
            c.fillRect(at, h - at - size, w - 2 * at, size);
            c.fillRect(w - at - size, at, size, h - 2 * at);
        };
        rim(0, 2, shade(base, 0.35), shade(base, 0.35));
        rim(2, 2, shade(base, 1.75), shade(base, 1.2));
        rim(4, 2, shade(base, 1.25), shade(base, 0.8));
        rim(6, 1, shade(base, 0.5), shade(base, 1.4));
        for (const [x, y] of [[0, 0], [w - 2, 0], [0, h - 2], [w - 2, h - 2]])
            c.clearRect(x, y, 2, 2);
    }
}
