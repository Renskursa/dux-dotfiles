import QtQuick
import qs.Common

// How things move, colours too: each theme has its speed and its way, in Customize under "Theme settings".
// quick: under the mouse; slow: what takes its time
PropertyAnimation {
    property string pace: ""
    duration: Theme.reduceMotion ? 0 : (pace === "quick" ? 120 : pace === "slow" ? 700 : 240) * 100 / Math.max(10, Themes.option("speed", 100))
    easing.type: ({ "Soft landing": Easing.OutCubic, "Soft both ways": Easing.InOutCubic, "Even": Easing.Linear, "Past it and back": Easing.OutBack, "Bouncing": Easing.OutBounce })[Themes.option("ease", "")] ?? Easing.OutCubic
}
