pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool drawerOpen: false
    property bool controlCenterOpen: false
    property bool notificationsOpen: false
    property bool monitorOpen: false
    property bool powerMenuOpen: false
    property bool locked: false
    property var activeGlobalMenuItem: null

    // Floating OSD State
    property bool osdVisible: false
    property string osdIcon: "volume_up"
    property string osdLabel: "Volume"
    property real osdValue: 0.5
    property bool osdHasProgress: true

    Timer {
        id: osdHideTimer
        interval: 1600
        onTriggered: root.osdVisible = false
    }

    function showOsd(iconName: string, label: string, value: real, hasProgress: bool): void {
        root.osdIcon = iconName;
        root.osdLabel = label;
        root.osdValue = Math.max(0, Math.min(1, value));
        root.osdHasProgress = hasProgress;
        root.osdVisible = true;
        osdHideTimer.restart();
    }

    function closeAllPopups(): void {
        drawerOpen = false;
        controlCenterOpen = false;
        notificationsOpen = false;
        monitorOpen = false;
        powerMenuOpen = false;
        activeGlobalMenuItem = null;
    }

    function toggleDrawer(): void {
        const next = !drawerOpen;
        closeAllPopups();
        drawerOpen = next;
    }

    function toggleControlCenter(): void {
        const next = !controlCenterOpen;
        closeAllPopups();
        controlCenterOpen = next;
    }

    function toggleNotifications(): void {
        const next = !notificationsOpen;
        closeAllPopups();
        notificationsOpen = next;
    }

    function toggleMonitor(): void {
        const next = !monitorOpen;
        closeAllPopups();
        monitorOpen = next;
    }

    function togglePowerMenu(): void {
        const next = !powerMenuOpen;
        closeAllPopups();
        powerMenuOpen = next;
    }
}
