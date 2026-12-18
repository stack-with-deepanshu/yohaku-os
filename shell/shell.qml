//@ pragma IconTheme Yohaku-Twilight
//@ pragma ShellId org.yohaku.Shell

import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "components"

ShellRoot {
    id: root

    // Expose Quickshell IPC commands (`qs ipc call yohaku <method>`)
    IpcHandler {
        target: "yohaku"

        function toggleDrawer(): void {
            ShellState.toggleDrawer();
        }

        function toggleControlCenter(): void {
            ShellState.toggleControlCenter();
        }

        function toggleNotifications(): void {
            ShellState.toggleNotifications();
        }

        function toggleMonitor(): void {
            ShellState.toggleMonitor();
        }

        function toggleScreenshot(): void {
            ShellState.toggleScreenshot("");
        }

        function togglePowerMenu(): void {
            ShellState.togglePowerMenu();
        }

        function toggleClipboard(): void {
            ShellState.toggleClipboard();
        }

        function toggleMissionControl(): void {
            ShellState.toggleMissionControl();
        }

        function toggleAppExpose(): void {
            ShellState.toggleAppExpose();
        }

        function lock(): void {
            ShellState.closeAllPopups();
            ShellState.locked = true;
        }

        function showOsd(iconName: string, label: string, value: real): void {
            ShellState.showOsd(iconName, label, value, true);
        }
    }

    // Per-monitor YohakuOS shell surfaces
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: screenScope
            required property var modelData

            WallpaperBackdrop { modelData: screenScope.modelData }
            DesktopLayer { modelData: screenScope.modelData }
            SystemMonitor { modelData: screenScope.modelData }
            TopBar { modelData: screenScope.modelData }
            LeftRail { modelData: screenScope.modelData }
            CaelestiaFrame { modelData: screenScope.modelData }
            PowerCornerButton { modelData: screenScope.modelData }
            Dock { modelData: screenScope.modelData }
            PopupDismissLayer { modelData: screenScope.modelData }
            AppDrawer { modelData: screenScope.modelData }
            ControlPopup { modelData: screenScope.modelData }
            ScreenshotOverlay { modelData: screenScope.modelData }
            DesktopContextMenu { modelData: screenScope.modelData }
            NotificationCenter { screen: screenScope.modelData }
            ClipboardPopup { screen: screenScope.modelData }
            MissionControl { modelData: screenScope.modelData }
            OsdOverlay { modelData: screenScope.modelData }
            PowerMenu { modelData: screenScope.modelData }

            Loader {
                id: startupSplashLoader
                active: true
                sourceComponent: StartupSplash {
                    screenData: screenScope.modelData
                    onFinished: startupSplashLoader.active = false
                }
            }
        }
    }

    // Global LockScreen & Polkit Auth Agent
    LockScreen {}
    PolkitDialog {}
}
