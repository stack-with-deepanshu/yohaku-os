import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// Dual-mode Interactive System Monitor:
// 1) Calm persistent interactive desktop widget on WlrLayer.Bottom (stays behind windows).
// 2) On-demand interactive Overlay HUD triggered anytime via TopBar live telemetry pill.
Scope {
    id: monScope
    required property var modelData

    // 1. Desktop Widget Layer (interactive when desktop visible, automatically behind open windows)
    PanelWindow {
        screen: monScope.modelData
        visible: Theme.showSystemMonitor

        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "yohaku-sysmon-desktop"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            right: true
        }
        margins {
            top: 52
            right: 22
        }

        implicitWidth: desktopCard.implicitWidth
        implicitHeight: desktopCard.implicitHeight
        color: "transparent"

        SystemMonitorCard {
            id: desktopCard
            anchors.fill: parent
            showCloseButton: false
            expanded: true
        }
    }

    // 2. TopBar Interactive Popover HUD (accessible even over fullscreen / tiled apps)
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
        color: "transparent"

        SystemMonitorCard {
            id: overlayCard
            anchors.fill: parent
            showCloseButton: true
            expanded: true
            onCloseRequested: ShellState.monitorOpen = false
        }
    }
}
