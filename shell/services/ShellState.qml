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
    property bool contextMenuOpen: false
    property bool screenshotOpen: false
    property bool clipboardOpen: false
    property bool missionControlOpen: false
    property bool appExposeOpen: false
    property string screenshotScreenName: ""
    property real contextMenuX: 160
    property real contextMenuY: 160
    property string contextMenuScreenName: ""
    property string contextMenuKind: "desktop"
    property var contextMenuTarget: null
    property bool promptDialogOpen: false
    property string promptMode: "newFolder"
    property string promptTitle: "New Folder"
    property string promptDefaultValue: "New Folder"
    property string promptTargetName: ""
    property bool locked: false
    property var activeGlobalMenuItem: null
    property bool barMenuOpen: false
    property real brightnessLevel: 0.8
    property int unreadNotificationCount: 0
    property string latestNotificationSummary: ""

    signal closeBarMenus()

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
        if (iconName === "brightness_6" && hasProgress)
            root.brightnessLevel = root.osdValue;
        root.osdVisible = true;
        osdHideTimer.restart();
    }

    function closeAllPopups(): void {
        drawerOpen = false;
        controlCenterOpen = false;
        notificationsOpen = false;
        monitorOpen = false;
        powerMenuOpen = false;
        contextMenuOpen = false;
        promptDialogOpen = false;
        screenshotOpen = false;
        clipboardOpen = false;
        missionControlOpen = false;
        appExposeOpen = false;
        activeGlobalMenuItem = null;
        barMenuOpen = false;
        closeBarMenus();
    }

    function openContextMenu(screenName: string, x: real, y: real, kind: string, target: var): void {
        closeAllPopups();
        contextMenuScreenName = screenName || "";
        contextMenuX = x;
        contextMenuY = y;
        contextMenuKind = kind || "desktop";
        contextMenuTarget = target || null;
        contextMenuOpen = true;
    }

    function openPromptDialog(mode: string, title: string, defaultValue: string, targetName: string, screenName: string): void {
        closeAllPopups();
        contextMenuScreenName = screenName || "";
        promptMode = mode || "newFolder";
        promptTitle = title || "New Folder";
        promptDefaultValue = defaultValue || "";
        promptTargetName = targetName || "";
        promptDialogOpen = true;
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

    function toggleScreenshot(screenName: string): void {
        const next = !screenshotOpen;
        closeAllPopups();
        screenshotScreenName = screenName || "";
        screenshotOpen = next;
    }

    function togglePowerMenu(): void {
        const next = !powerMenuOpen;
        closeAllPopups();
        powerMenuOpen = next;
    }

    function toggleClipboard(): void {
        const next = !clipboardOpen;
        closeAllPopups();
        clipboardOpen = next;
    }

    function toggleMissionControl(): void {
        const next = !missionControlOpen;
        closeAllPopups();
        missionControlOpen = next;
    }

    function toggleAppExpose(): void {
        const next = !appExposeOpen;
        closeAllPopups();
        appExposeOpen = next;
    }
}
