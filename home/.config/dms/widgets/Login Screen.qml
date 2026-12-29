import QtQuick
import Quickshell
import qs.Modules.Plugins
import qs.Services
import "../widgets-shared"

// A lock screen of your own: ~/.config/dms/looks/<look>/loginCard.qml draws it and gets this as its card. Typing and checking
// the password stay with Dux's own box, which is only invisible meanwhile. If the code does not load, that box is there as usual.
// widget: loginCard
DesktopPluginComponent {
    id: root

    property var screen: null
    property var lockHost: null
    property real defaultWidth: screen?.width ?? 1920
    property real defaultHeight: screen?.height ?? 1080

    readonly property Item box: lockHost?.authWidget ?? null
    readonly property var pam: lockHost?.pam ?? null
    readonly property bool trial: lockHost?.demoMode ?? true // in Dux's editor
    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property int typed: trial ? 8 : lockHost.passwordBuffer.length
    readonly property bool opening: lockHost?.unlocking ?? false
    readonly property bool busy: (pam?.authBusy ?? false) && !opening
    readonly property bool failed: (lockHost?.pamState ?? "") !== "" && typed === 0 // until the next try
    readonly property string notice: pam?.lockMessage ?? "" // from the system, such as how long to wait
    readonly property string message: notice || (typed && lockHost?.pamState ? "" : box?.currentAuthFeedbackText?.() ?? "") // in the language of Dux
    readonly property bool capsLock: DMSService.capsLockState

    function login(): void {
        if (!trial && !opening && !pam.authBusy && !pam.u2fPending)
            pam.submitPassword();
    }
    function clear(): void {
        if (!trial)
            lockHost.passwordEdited("");
    }
    function power(): void {
        lockHost?.showPowerMenu();
    }

    Look { id: own; card: root }
    Binding {
        target: root.box
        property: "opacity"
        value: 0
        when: own.shown && root.lockScreen
    }
}
