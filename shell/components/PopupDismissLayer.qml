import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow {
    id: dismissLayer

    required property var modelData
    screen: modelData

    readonly property bool hasDismissablePopup: ShellState.controlCenterOpen
        || ShellState.notificationsOpen
        || ShellState.monitorOpen
        || ShellState.powerMenuOpen
        || ShellState.barMenuOpen
        || ShellState.contextMenuOpen
        || ShellState.clipboardOpen
        || ShellState.missionControlOpen
        || ShellState.appExposeOpen

    visible: hasDismissablePopup

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-dismiss"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: hasDismissablePopup ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    margins {
        top: 36
    }

    color: "transparent"

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        focus: dismissLayer.hasDismissablePopup
        onPressed: (mouse) => {
            mouse.accepted = true;
            ShellState.closeAllPopups();
        }
        Keys.onEscapePressed: ShellState.closeAllPopups()
    }
}
