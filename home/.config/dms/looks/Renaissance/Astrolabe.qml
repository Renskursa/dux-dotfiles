import QtQuick

// The clock itself, 560 by 616. The sun and the moon are where they really are in the zodiac, and the moon has its phase.
Item {
    id: root
    property date date
    property string note // after the date on the ribbon
    property bool zodiac: true
    property bool ribbon: true
    property bool latin: true
    property string plain // the date where it is not in Latin
    width: 560
    height: ribbon ? 616 : 560

    Fonts {}

    readonly property real days: date.getTime() / 86400000 - 10957.5 // since noon on the first day of 2000
    function sine(degrees: real): real { return Math.sin(degrees * Math.PI / 180); }
    // Close enough to a degree.
    readonly property real sunAt: {
        const g = 357.528 + 0.9856003 * days;
        return 280.46 + 0.9856474 * days + 1.915 * sine(g) + 0.02 * sine(2 * g);
    }
    readonly property real moonAt: {
        const m = 134.963 + 13.064993 * days, d = 297.85 + 12.190749 * days;
        return 218.316 + 13.176396 * days + 6.289 * sine(m) + 1.274 * sine(2 * d - m) + 0.658 * sine(2 * d) - 0.186 * sine(357.528 + 0.9856003 * days);
    }
    readonly property int phase: ((Math.round((moonAt - sunAt) / 360 * 32) % 32) + 32) % 32

    function roman(n: int): string {
        let text = "";
        for (const [value, sign] of [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]])
            for (; n >= value; n -= value)
                text += sign;
        return text;
    }
    readonly property string dated: !latin ? plain : "Dies " + ["Solis", "Lunae", "Martis", "Mercurii", "Iovis", "Veneris", "Saturni"][date.getDay()] + " · " + roman(date.getDate()) + " "
        + ["Ianuarii", "Februarii", "Martii", "Aprilis", "Maii", "Iunii", "Iulii", "Augusti", "Septembris", "Octobris", "Novembris", "Decembris"][date.getMonth()]

    Piece { name: "dial" }

    // On the zodiac, where Aries begins on the left.
    component Planet: Item {
        property real at
        x: 280 - 134 * Math.cos(at * Math.PI / 180)
        y: 280 + 134 * Math.sin(at * Math.PI / 180)
        visible: root.zodiac
    }
    Planet { at: root.sunAt; Piece { anchors.centerIn: parent; name: "sun" } }
    Planet {
        at: root.moonAt
        Item {
            anchors.centerIn: parent
            width: 36
            height: 36
            clip: true
            Piece { x: -36 * root.phase; name: "moon"; mipmap: false }
        }
    }

    component Hand: Piece {
        property real pivot
        property real turn
        x: 280 - width / 2
        y: 280 - pivot
        antialiasing: true
        transform: Rotation { origin.x: width / 2; origin.y: pivot; angle: turn }
    }
    Hand { name: "hour"; pivot: 225; turn: (root.date.getHours() % 12) * 30 + root.date.getMinutes() / 2 }
    Hand { name: "minute"; pivot: 255; turn: root.date.getMinutes() * 6 }
    Piece { x: 266; y: 266; name: "pin" }

    Piece {
        visible: root.ribbon
        x: 45
        y: 540
        name: "ribbon"
        Words {
            x: 56
            y: 12
            width: 358
            height: 38
            capitals: true
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            font { pixelSize: 19; weight: Font.Bold }
            color: "#5a1a10"
            text: [root.dated, root.note].filter(Boolean).join(" · ")
        }
    }
}
