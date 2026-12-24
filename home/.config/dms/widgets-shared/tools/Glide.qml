import QtQuick
import qs.Common

// Moves the way Dux does, or at once where less movement is wanted:  Glide on x {}
Behavior {
    id: root
    property var curve: Theme.expressiveCurves.expressiveFastSpatial
    enabled: !Theme.reduceMotion
    NumberAnimation {
        duration: Theme.expressiveDurations.expressiveFastSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.curve
    }
}
