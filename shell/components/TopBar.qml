import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Networking
import "../services"
import "widgets"

// Unified Top Bar (Cutefish Global Menu + YohakuOS System Menu + Dynamic Island + Status/Control Trigger)
// Matches Theme.surfaceLow seamlessly with LeftRail (46px) and Right/Bottom Caelestia frame (8px).
PanelWindow {
    id: topBar

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-topbar"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 36
    color: Theme.surfaceLow

    property bool yohakuMenuOpen: false
    property var openMenuAnchorItem: null
    property var openMenuData: null
    property bool windowActionsOpen: false
    property var windowActionsAnchorItem: null
    property string syntheticMenuKind: ""
    property bool switchingMenu: false
    property string dateText: Qt.formatDateTime(new Date(), "ddd MMM d")

    function syncBarMenuState(): void {
        ShellState.barMenuOpen = topBar.switchingMenu
            || topBar.yohakuMenuOpen
            || (topBar.openMenuData !== null && topBar.openMenuAnchorItem !== null)
            || (topBar.windowActionsOpen && topBar.windowActionsAnchorItem !== null);
    }

    onYohakuMenuOpenChanged: syncBarMenuState()
    onOpenMenuDataChanged: syncBarMenuState()
    onWindowActionsOpenChanged: syncBarMenuState()

    Connections {
        target: ShellState
        function onCloseBarMenus(): void {
            topBar.switchingMenu = false;
            topBar.yohakuMenuOpen = false;
            topBar.openMenuData = null;
            topBar.openMenuAnchorItem = null;
            topBar.windowActionsOpen = false;
            topBar.windowActionsAnchorItem = null;
            topBar.syntheticMenuKind = "";
            topBar.syncBarMenuState();
        }
        function onControlCenterOpenChanged(): void { if (ShellState.controlCenterOpen) ShellState.closeBarMenus(); }
        function onNotificationsOpenChanged(): void { if (ShellState.notificationsOpen) ShellState.closeBarMenus(); }
        function onMonitorOpenChanged(): void { if (ShellState.monitorOpen) ShellState.closeBarMenus(); }
        function onPowerMenuOpenChanged(): void { if (ShellState.powerMenuOpen) ShellState.closeBarMenus(); }
        function onDrawerOpenChanged(): void { if (ShellState.drawerOpen) ShellState.closeBarMenus(); }
    }

    Connections {
        target: GlobalMenuService
        function onItemsChanged(): void {
            if (!topBar.openMenuData || !GlobalMenuService.items)
                return;
            const curId = topBar.openMenuData.id;
            const fresh = GlobalMenuService.items.find(it => it && it.id === curId);
            if (fresh)
                topBar.openMenuData = fresh;
        }
    }

    readonly property string activeAppId: {
        if (GlobalMenuService.appName && GlobalMenuService.appName !== "YohakuOS") {
            return GlobalMenuService.appName;
        }
        return (MangoIpc.focusedClient && MangoIpc.focusedClient.appid) ? MangoIpc.focusedClient.appid : "YohakuOS";
    }

    readonly property string activeAppDisplay: {
        const raw = activeAppId || "YohakuOS";
        const low = raw.toLowerCase();
        if (low === "yohakuos") return "YohakuOS";
        if (low.includes("nautilus")) return "Files";
        if (low === "foot" || low === "footclient") return "Terminal";
        if (low.includes("yohaku-hub") || low.includes("org.yohaku.hub")) return "System Settings";
        if (low.includes("firefox")) return "Firefox";
        if (low.includes("vivaldi")) return "Vivaldi";
        if (low.includes("chrome")) return "Chrome";
        if (low.includes("code")) return "Code";
        const dot = raw.lastIndexOf(".");
        return dot >= 0 && dot < raw.length - 1 ? raw.slice(dot + 1) : raw;
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: topBar.dateText = Qt.formatDateTime(new Date(), "ddd MMM d")
    }

    readonly property var activePlayer: {
        const players = Mpris.players.values;
        for (let i = 0; i < players.length; ++i) {
            if (players[i].playbackState === MprisPlaybackState.Playing) {
                return players[i];
            }
        }
        return players.length > 0 ? players[0] : null;
    }

    // Inner viewport hairline (inset inside LeftRail + 18px radius and RightBezel + 18px radius)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.leftRailWidth + 18
        anchors.rightMargin: 8 + 18
        height: 1
        color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: ShellState.closeAllPopups()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 12
        spacing: 10

        // ============================================================
        // LEFT: YohakuOS System Menu Pill + Cutefish Global Menu
        // ============================================================
        Row {
            id: leftRow
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            // YohakuOS System Menu Trigger (macOS Apple-Menu equivalent)
            Rectangle {
                id: brandBtn
                width: brandRow.implicitWidth + 16
                height: 26
                radius: Theme.radiusPill
                color: topBar.yohakuMenuOpen
                       ? Theme.colorWithAlpha(Theme.primary, 0.18)
                       : (brandMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: 6
                    Image {
                        width: 18
                        height: 18
                        source: Theme.brandMonoMark
                        sourceSize: Qt.size(24, 24)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: "YohakuOS"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.fgOnSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: brandMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const wasOpen = topBar.yohakuMenuOpen;
                        ShellState.closeAllPopups();
                        if (!wasOpen) {
                            topBar.yohakuMenuOpen = true;
                            topBar.syncBarMenuState();
                        }
                    }
                }
            }

            Rectangle {
                visible: Theme.showGlobalMenu
                width: 1
                height: 14
                color: Theme.outlineVariant
                anchors.verticalCenter: parent.verticalCenter
            }

            // Cutefish-style Active App Name & Global Menu (live DBusMenu OR File/View/Window actions)
            Row {
                visible: Theme.showGlobalMenu
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    visible: topBar.activeAppDisplay !== "YohakuOS"
                    text: topBar.activeAppDisplay
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.fgOnSurface
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 4
                    rightPadding: 6
                }

                Repeater {
                    model: GlobalMenuService.hasMenu ? GlobalMenuService.items : []
                    delegate: Rectangle {
                        id: gmBtn
                        required property var modelData
                        visible: modelData.visible !== false && !modelData.isSeparator
                        height: 24
                        width: gmLbl.implicitWidth + 14
                        radius: Theme.radiusSm
                        color: (topBar.openMenuData && topBar.openMenuData.id === modelData.id) || gmMa.containsMouse
                               ? Theme.surfaceHigh : "transparent"

                        Text {
                            id: gmLbl
                            anchors.centerIn: parent
                            text: modelData.cleanLabel || ""
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            color: modelData.enabled === false ? Theme.outline : Theme.fgOnSurface
                        }

                        MouseArea {
                            id: gmMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.hasChildren) {
                                    const isSame = topBar.openMenuData && topBar.openMenuData.id === modelData.id;
                                    if (isSame) {
                                        ShellState.closeAllPopups();
                                        return;
                                    }
                                    const targetId = modelData.id;
                                    const clickedData = modelData;
                                    ShellState.closeAllPopups();
                                    GlobalMenuService.aboutToShow(targetId);
                                    topBar.switchingMenu = true;
                                    topBar.syncBarMenuState();
                                    Qt.callLater(() => {
                                        if (!topBar.switchingMenu || !gmBtn)
                                            return;
                                        const fresh = GlobalMenuService.items
                                            ? GlobalMenuService.items.find(it => it && it.id === targetId)
                                            : null;
                                        topBar.switchingMenu = false;
                                        topBar.openMenuAnchorItem = gmBtn;
                                        topBar.openMenuData = fresh || clickedData;
                                        topBar.syncBarMenuState();
                                    });
                                } else {
                                    ShellState.closeAllPopups();
                                    GlobalMenuService.activateItem(modelData.id);
                                }
                            }
                        }
                    }
                }

                // Native Global File / View / Window Menus for apps without DBusMenu (GTK4 Files, Foot, Firefox, Settings)
                Repeater {
                    model: !GlobalMenuService.hasMenu ? ["File", "View", "Window"] : []
                    delegate: Rectangle {
                        id: synBtn
                        required property string modelData
                        readonly property bool isOpen: topBar.windowActionsOpen && topBar.syntheticMenuKind === modelData
                        height: 24
                        width: synLbl.implicitWidth + 14
                        radius: Theme.radiusSm
                        color: isOpen || synMa.containsMouse ? Theme.surfaceHigh : "transparent"

                        Text {
                            id: synLbl
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            color: Theme.fgOnSurface
                        }

                        MouseArea {
                            id: synMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const wasSame = topBar.windowActionsOpen && topBar.syntheticMenuKind === modelData;
                                if (wasSame) {
                                    ShellState.closeAllPopups();
                                    return;
                                }
                                ShellState.closeAllPopups();
                                topBar.switchingMenu = true;
                                topBar.windowActionsAnchorItem = synBtn;
                                topBar.syntheticMenuKind = modelData;
                                topBar.syncBarMenuState();
                                Qt.callLater(() => {
                                    if (!topBar.switchingMenu || !synBtn)
                                        return;
                                    topBar.switchingMenu = false;
                                    topBar.windowActionsOpen = true;
                                    topBar.syncBarMenuState();
                                });
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // ============================================================
        // CENTER: Sleek Caelestia Dynamic Island Pill
        // ============================================================
        Rectangle {
            id: dynamicIsland
            visible: Theme.showDynamicIsland
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: islandRow.implicitWidth + 24
            implicitHeight: 26
            radius: Theme.radiusPill
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
            scale: islandMa.containsMouse ? 1.02 : 1.0
            Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

            Row {
                id: islandRow
                anchors.centerIn: parent
                spacing: 8

                YohakuGlyph {
                    icon: topBar.activePlayer ? "graphic_eq" : "eco"
                    size: 14
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: {
                        if (topBar.activePlayer) {
                            const artist = topBar.activePlayer.trackArtist;
                            const title = topBar.activePlayer.trackTitle || "Playing Media";
                            return artist ? `${artist} — ${title}` : title;
                        }
                        return MangoIpc.focusedClient.title
                            ? MangoIpc.focusedClient.title
                            : "YohakuOS · Calm Focus";
                    }
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.fgOnSurface
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    width: Math.min(implicitWidth, 240)
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: topBar.activePlayer !== null
                    width: 18; height: 18; radius: 9
                    color: Theme.colorWithAlpha(Theme.primary, 0.14)
                    anchors.verticalCenter: parent.verticalCenter

                    YohakuGlyph {
                        anchors.centerIn: parent
                        icon: (topBar.activePlayer && topBar.activePlayer.playbackState === MprisPlaybackState.Playing)
                              ? "pause" : "play_arrow"
                        size: 12
                        color: Theme.primary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (topBar.activePlayer) {
                                topBar.activePlayer.togglePlaying();
                            }
                        }
                    }
                }
            }

            MouseArea {
                id: islandMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                z: -1
                onClicked: ShellState.toggleNotifications()
            }
        }

        Item { Layout.fillWidth: true }

        // ============================================================
        // RIGHT: Mission Control + Notes + Clipboard + Screenshot + Notifications + Control Center
        // ============================================================
        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            // Mission Control & App Expose Pill (3-finger swipe up / down)
            Rectangle {
                height: 26
                width: mcChipRow.implicitWidth + 16
                radius: Theme.radiusPill
                color: (ShellState.missionControlOpen || ShellState.appExposeOpen)
                       ? Theme.colorWithAlpha(Theme.primary, 0.20)
                       : (mcChipMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer)
                border.width: 1
                border.color: (ShellState.missionControlOpen || ShellState.appExposeOpen)
                              ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: mcChipRow
                    anchors.centerIn: parent
                    spacing: 5
                    YohakuGlyph { icon: "view_quilt"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "Windows"
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Theme.fgOnSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: mcChipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) ShellState.toggleAppExpose();
                        else ShellState.toggleMissionControl();
                    }
                }
            }

            // Quick Markdown Notes Trigger
            Rectangle {
                height: 26
                width: 28
                radius: Theme.radiusPill
                color: notesChipMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                border.width: 1
                border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: "edit_note"
                    size: 15
                    color: notesChipMa.containsMouse ? Theme.primary : Theme.fgOnSurface
                }

                MouseArea {
                    id: notesChipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["yohaku", "notes"])
                }
            }

            // Global Clipboard Trigger (Super+V)
            Rectangle {
                height: 26
                width: 28
                radius: Theme.radiusPill
                color: ShellState.clipboardOpen || clipChipMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                border.width: 1
                border.color: ShellState.clipboardOpen ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: "content_paste"
                    size: 13
                    color: ShellState.clipboardOpen || clipChipMa.containsMouse ? Theme.primary : Theme.fgOnSurface
                }

                MouseArea {
                    id: clipChipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleClipboard()
                }
            }

            // Built-in Screenshot Studio trigger
            Rectangle {
                height: 26
                width: 28
                radius: Theme.radiusPill
                color: ShellState.screenshotOpen || shotChipMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                border.width: 1
                border.color: ShellState.screenshotOpen ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: "photo_camera"
                    size: 14
                    color: ShellState.screenshotOpen || shotChipMa.containsMouse ? Theme.primary : Theme.fgOnSurface
                }

                MouseArea {
                    id: shotChipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleScreenshot(topBar.modelData.name || "")
                }
            }

            // Notifications Trigger with Unread Badge
            Rectangle {
                height: 26
                width: notifChipRow.implicitWidth + 14
                radius: Theme.radiusPill
                color: ShellState.notificationsOpen || notifChipMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                border.width: 1
                border.color: ShellState.notificationsOpen ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.45)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: notifChipRow
                    anchors.centerIn: parent
                    spacing: 4
                    YohakuGlyph {
                        icon: Theme.dndEnabled ? "notifications_off" : "notifications"
                        size: 14
                        color: ShellState.unreadNotificationCount > 0 || ShellState.notificationsOpen ? Theme.primary : Theme.fgOnSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: ShellState.unreadNotificationCount > 0
                        text: String(ShellState.unreadNotificationCount)
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: notifChipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleNotifications()
                }
            }

            Rectangle {
                height: 26
                width: statusRow.implicitWidth + 16
                radius: Theme.radiusPill
                color: ShellState.controlCenterOpen || statusMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    YohakuGlyph {
                        icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
                        size: 14
                        color: Networking.wifiEnabled ? Theme.primary : Theme.fgOnSurfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    YohakuGlyph {
                        icon: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio && Pipewire.defaultAudioSink.audio.muted)
                              ? "volume_off" : "volume_up"
                        size: 14
                        color: Theme.fgOnSurfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    YohakuGlyph {
                        visible: Theme.dndEnabled
                        icon: "notifications_off"
                        size: 13
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    YohakuGlyph {
                        visible: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
                        icon: UPower.onBattery ? "battery_5_bar" : "battery_charging_full"
                        size: 14
                        color: UPower.onBattery ? Theme.secondary : Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: Theme.showBatteryPercent && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
                        text: UPower.displayDevice.ready ? `${Math.round(UPower.displayDevice.percentage * 100)}%` : ""
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: Theme.fgOnSurfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle { visible: Theme.showDateInBar; width: 1; height: 12; color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }

                    Text {
                        visible: Theme.showDateInBar
                        text: topBar.dateText
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Theme.fgOnSurface
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    YohakuGlyph {
                        icon: "tune"
                        size: 14
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: statusMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleControlCenter()
                }
            }
        }
    }

    // ============================================================
    // YOHAKUOS SYSTEM MENU POPUP (macOS Apple Menu style)
    // ============================================================
    PopupWindow {
        id: yohakuMenuPopup
        visible: topBar.yohakuMenuOpen
        anchor.item: brandBtn
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        grabFocus: false
        onVisibleChanged: {
            if (!visible && !topBar.switchingMenu) {
                topBar.yohakuMenuOpen = false;
                topBar.syncBarMenuState();
            }
        }

        implicitWidth: 232
        implicitHeight: yohakuMenuCol.implicitHeight + 16
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.92)
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
                id: yohakuMenuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 2

                Repeater {
                    model: [
                        { id: "about", label: "About This YohakuOS", icon: "info", sep: false },
                        { id: "settings", label: "System Settings...", icon: "settings", sep: false },
                        { id: "sep1", label: "", icon: "", sep: true },
                        { id: "drawer", label: "App Launcher", icon: "apps", sep: false },
                        { id: "apps_folder", label: "Applications Folder", icon: "folder_special", sep: false },
                        { id: "mission", label: "Mission Control", icon: "view_quilt", sep: false },
                        { id: "notes", label: "Yohaku Notes", icon: "edit_note", sep: false },
                        { id: "clipboard", label: "Global Clipboard (Super+V)", icon: "content_paste", sep: false },
                        { id: "screenshot", label: "Screenshot Studio...", icon: "photo_camera", sep: false },
                        { id: "sep2", label: "", icon: "", sep: true },
                        { id: "lock", label: "Lock Screen", icon: "lock", sep: false },
                        { id: "sleep", label: "Sleep", icon: "bedtime", sep: false },
                        { id: "restart", label: "Restart...", icon: "restart_alt", sep: false },
                        { id: "poweroff", label: "Shut Down...", icon: "power_settings_new", sep: false }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: yohakuMenuCol.width
                        height: modelData.sep ? 9 : 30

                        Rectangle {
                            visible: modelData.sep
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 6
                            height: 1
                            color: Theme.outlineVariant
                        }

                        Rectangle {
                            visible: !modelData.sep
                            anchors.fill: parent
                            radius: Theme.radiusSm
                            color: vMenuMa.containsMouse
                                   ? (modelData.id === "poweroff" ? Theme.errorContainer : Theme.surfaceHigh)
                                   : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                YohakuGlyph {
                                    icon: modelData.icon
                                    size: 15
                                    color: modelData.id === "poweroff" ? Theme.error : Theme.primary
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    color: modelData.id === "poweroff" ? Theme.error : Theme.fgOnSurface
                                }
                            }

                            MouseArea {
                                id: vMenuMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    topBar.yohakuMenuOpen = false;
                                    if (modelData.id === "about") {
                                        Theme.openSettingsHub("general");
                                    } else if (modelData.id === "settings") {
                                        Theme.openSettingsHub();
                                    } else if (modelData.id === "drawer") {
                                        ShellState.toggleDrawer();
                                    } else if (modelData.id === "apps_folder") {
                                        Quickshell.execDetached(["sh", "-c", "yohaku sync-apps >/dev/null 2>&1 || true; exec xdg-open \"$HOME/Applications\""]);
                                    } else if (modelData.id === "mission") {
                                        ShellState.toggleMissionControl();
                                    } else if (modelData.id === "notes") {
                                        Quickshell.execDetached(["yohaku", "notes"]);
                                    } else if (modelData.id === "clipboard") {
                                        ShellState.toggleClipboard();
                                    } else if (modelData.id === "screenshot") {
                                        ShellState.toggleScreenshot(topBar.modelData.name || "");
                                    } else if (modelData.id === "lock") {
                                        ShellState.locked = true;
                                    } else if (modelData.id === "sleep") {
                                        Quickshell.execDetached(["systemctl", "suspend"]);
                                    } else if (modelData.id === "restart") {
                                        Quickshell.execDetached(["systemctl", "reboot"]);
                                    } else if (modelData.id === "poweroff") {
                                        Quickshell.execDetached(["systemctl", "poweroff"]);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ============================================================
    // GLOBAL MENU CASCADE POPUP (DBusMenu)
    // ============================================================
    PopupWindow {
        id: globalMenuPopup
        visible: topBar.openMenuData !== null && topBar.openMenuAnchorItem !== null
        anchor.item: topBar.openMenuAnchorItem
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        grabFocus: false
        onVisibleChanged: {
            if (!visible && !topBar.switchingMenu) {
                topBar.openMenuData = null;
                topBar.openMenuAnchorItem = null;
                topBar.syncBarMenuState();
            }
        }

        implicitWidth: 250
        implicitHeight: Math.min(440, menuCol.implicitHeight + 16)
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.92)
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
                id: menuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 2

                Repeater {
                    model: topBar.openMenuData ? (topBar.openMenuData.children || []) : []
                    delegate: Item {
                        required property var modelData
                        width: menuCol.width
                        height: modelData.isSeparator ? 9 : 32

                        Rectangle {
                            visible: modelData.isSeparator
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 6
                            height: 1
                            color: Theme.outlineVariant
                        }

                        Rectangle {
                            visible: !modelData.isSeparator
                            anchors.fill: parent
                            radius: Theme.radiusSm
                            color: itemMa.containsMouse && modelData.enabled !== false ? Theme.surfaceHigh : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.cleanLabel || ""
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    color: modelData.enabled === false ? Theme.outline : Theme.fgOnSurface
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: (modelData.shortcut || "") !== ""
                                    text: modelData.shortcut || ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.fgOnSurfaceVariant
                                }
                            }

                            MouseArea {
                                id: itemMa
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: modelData.enabled !== false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    GlobalMenuService.activateItem(modelData.id);
                                    topBar.openMenuData = null;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ============================================================
    // WINDOW ACTIONS FALLBACK POPUP (Minimize/Maximize/Float/Snap/Close)
    // ============================================================
    PopupWindow {
        id: windowActionsPopup
        visible: topBar.windowActionsOpen && topBar.windowActionsAnchorItem !== null
        anchor.item: topBar.windowActionsAnchorItem
        anchor.edges: Edges.Bottom | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        grabFocus: false
        onVisibleChanged: {
            if (!visible && !topBar.switchingMenu) {
                topBar.windowActionsOpen = false;
                topBar.windowActionsAnchorItem = null;
                topBar.syntheticMenuKind = "";
                topBar.syncBarMenuState();
            }
        }

        implicitWidth: 220
        implicitHeight: winActCol.implicitHeight + 16
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.92)
            border.width: 1
            border.color: Theme.outlineVariant

            Column {
                id: winActCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 2

                Repeater {
                    model: {
                        if (topBar.syntheticMenuKind === "File") {
                            return [
                                { id: "new_app", label: topBar.activeAppDisplay !== "YohakuOS" ? `New ${topBar.activeAppDisplay} Window` : "New Files Window", icon: "open_in_new", danger: false },
                                { id: "new_term", label: "New Terminal (Foot)", icon: "terminal", danger: false },
                                { id: "open_home", label: "Open Home Folder", icon: "folder_open", danger: false },
                                { id: "shot", label: "Take Screenshot...", icon: "photo_camera", danger: false },
                                { id: "settings", label: "System Settings...", icon: "settings", danger: false },
                                { id: "close", label: "Close Window", icon: "close", danger: true }
                            ];
                        }
                        if (topBar.syntheticMenuKind === "View") {
                            return [
                                { id: "mission", label: "Mission Control (All Windows)", icon: "view_quilt", danger: false },
                                { id: "expose", label: "App Exposé (Current App)", icon: "view_carousel", danger: false },
                                { id: "overview", label: "Workspace Overview", icon: "space_dashboard", danger: false },
                                { id: "full", label: "Toggle Fullscreen", icon: "fullscreen", danger: false },
                                { id: "layout", label: `Cycle Layout (${MangoIpc.activeLayoutName})`, icon: "view_quilt", danger: false },
                                { id: "clipboard", label: "Clipboard History (Super+V)", icon: "content_paste", danger: false },
                                { id: "dock", label: Theme.dockPosition === "left" ? "Move Dock to Bottom" : "Move Dock to Left", icon: "dock_to_bottom", danger: false }
                            ];
                        }
                        return [
                            { id: "min", label: "Minimize", icon: "minimize", danger: false },
                            { id: "max", label: "Maximize / Restore", icon: "crop_square", danger: false },
                            { id: "float", label: "Toggle Float / Tile", icon: "filter_none", danger: false },
                            { id: "left", label: "Snap Left Half", icon: "align_horizontal_left", danger: false },
                            { id: "right", label: "Snap Right Half", icon: "align_horizontal_right", danger: false },
                            { id: "center", label: "Center Floating Window", icon: "center_focus_strong", danger: false },
                            { id: "close", label: "Close Window", icon: "close", danger: true }
                        ];
                    }
                    delegate: Rectangle {
                        required property var modelData
                        width: winActCol.width
                        height: 32
                        radius: Theme.radiusSm
                        color: wActMa.containsMouse ? (modelData.danger ? Theme.errorContainer : Theme.surfaceHigh) : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            YohakuGlyph {
                                icon: modelData.icon
                                size: 16
                                color: modelData.danger ? Theme.error : Theme.fgOnSurfaceVariant
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                color: modelData.danger ? Theme.error : Theme.fgOnSurface
                            }
                        }

                        MouseArea {
                            id: wActMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellState.closeAllPopups();
                                if (modelData.id === "new_app") {
                                    const aid = topBar.activeAppId;
                                    if (aid && aid !== "YohakuOS") {
                                        const e = DesktopEntries.heuristicLookup(aid);
                                        if (e) e.execute();
                                        else Quickshell.execDetached([aid]);
                                    } else {
                                        Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") || "/"]);
                                    }
                                } else if (modelData.id === "new_term") Quickshell.execDetached(["foot"]);
                                else if (modelData.id === "open_home") Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") || "/"]);
                                else if (modelData.id === "shot") ShellState.toggleScreenshot(topBar.modelData.name || "");
                                else if (modelData.id === "settings") Theme.openSettingsHub();
                                else if (modelData.id === "full") MangoIpc.toggleFullscreen();
                                else if (modelData.id === "mission") ShellState.toggleMissionControl();
                                else if (modelData.id === "expose") ShellState.toggleAppExpose();
                                else if (modelData.id === "overview") MangoIpc.toggleOverview();
                                else if (modelData.id === "clipboard") ShellState.toggleClipboard();
                                else if (modelData.id === "layout") MangoIpc.switchLayout();
                                else if (modelData.id === "dock") Theme.toggleDockPosition();
                                else if (modelData.id === "min") MangoIpc.minimizeFocused();
                                else if (modelData.id === "max") MangoIpc.maximizeFocused();
                                else if (modelData.id === "float") MangoIpc.toggleFocusedFloating();
                                else if (modelData.id === "left") MangoIpc.snapFocused("left");
                                else if (modelData.id === "right") MangoIpc.snapFocused("right");
                                else if (modelData.id === "center") Quickshell.execDetached(["mmsg", "dispatch", "centerwin"]);
                                else if (modelData.id === "close") MangoIpc.closeFocused();
                            }
                        }
                    }
                }
            }
        }
    }
}
