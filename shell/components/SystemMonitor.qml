import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// TopBar Interactive Popover HUD for System Monitor (accessible even over fullscreen / tiled apps).
// The calm, movable desktop card lives directly inside DesktopLayer (WlrLayer.Bottom) for smooth 60 FPS dragging.
Scope {
    id: monScope
    required property var modelData

    PanelWindow {
        screen: monScope.modelData
        visible: ShellState.monitorOpen

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-sysmon-overlay"
        WlrLayershell.keyboardFocus: ShellState.monitorOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        anchors {
            top: true
            right: true
        }
        margins {
            top: 44
            right: 16
        }

        implicitWidth: overlayCard.implicitWidth
        implicitHeight: overlayCard.implicitHeight
        mask: Region { item: overlayCard; radius: Theme.radiusLg }
        color: "transparent"

        SystemMonitorCard {
            id: overlayCard
            anchors.fill: parent
            showCloseButton: true
            expanded: true
            screenName: monScope.modelData.name || ""
            onCloseRequested: ShellState.monitorOpen = false
        }
    }
}
