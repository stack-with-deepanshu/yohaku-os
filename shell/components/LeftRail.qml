import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../services"
import "widgets"

// Caelestia-inspired Left Navigation Rail:
// - Bottom Dock mode (46px): Overview + Workspaces | Center Vertical Dynamic Greeting | Tray & Clock
// - Left Dock mode (52px): Infused vertical App Dock inside LeftRail + Compact Greeting + Move Dock switch
PanelWindow {
    id: rail

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-leftrail"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        top: true
        bottom: true
    }
    margins {
        top: 36
        bottom: 8
    }

    implicitWidth: Theme.leftRailWidth
    color: Theme.surfaceLow

    property string hourText: Qt.formatDateTime(new Date(), Theme.clock24h ? "HH" : "hh")
    property string minText: Qt.formatDateTime(new Date(), "mm")
    property int currentHour: new Date().getHours()

    function updateClock(): void {
        const now = new Date();
        rail.hourText = Qt.formatDateTime(now, Theme.clock24h ? "HH" : "hh");
        rail.minText = Qt.formatDateTime(now, "mm");
        rail.currentHour = now.getHours();
    }

    Connections {
        target: Theme
        function onClock24hChanged() {
            rail.updateClock();
        }
    }

    readonly property bool leftDockActive: Theme.dockPosition === "left"

    readonly property string timeGreeting: {
        const h = rail.currentHour;
        if (h >= 5 && h < 12) return "Good morning";
        if (h >= 12 && h < 17) return "Good afternoon";
        if (h >= 17 && h < 21) return "Good evening";
        return "Midnight calm";
    }

    readonly property string greetingBannerText: {
        const user = Theme.shellCfg.userName || Quickshell.env("USER") || "Explorer";
        const base = `${rail.timeGreeting}, ${user}`;
        const mode = Theme.railGreetingMode || "auto";
        const custom = (Theme.railGreetingCustom || "").trim();
        if (mode === "custom" && custom.length > 0) {
            return custom;
        }
        if (mode === "both" && custom.length > 0) {
            return `${base}  ·  ${custom}`;
        }
        return base;
    }

    readonly property var dockAppsModel: {
        const out = [];
        const seen = {};
        const pinned = Theme.pinnedApps || [];
        const list = ToplevelManager.toplevels.values;

        for (let i = 0; i < pinned.length; ++i) {
            const p = pinned[i];
            const lower = p.toLowerCase();
            if (lower.includes("yohaku-hub") || lower.includes("org.yohaku.hub") || lower.includes("yohaku-settings")) continue;
            seen[lower] = true;
            let matched = null;
            for (let j = 0; j < list.length; ++j) {
                if ((list[j].appId || "").toLowerCase().includes(lower)) {
                    matched = list[j];
                    break;
                }
            }
            out.push({ appId: p, toplevel: matched, pinned: true });
        }

        for (let k = 0; k < list.length; ++k) {
            const t = list[k];
            const aid = (t.appId || "").trim();
            if (!aid) continue;
            const lower = aid.toLowerCase();
            if (lower.includes("quickshell") || lower.includes("yohaku-shell") ||
                lower.includes("yohaku-hub") || lower.includes("org.yohaku.hub") || lower.includes("yohaku-settings")) continue;
            let already = false;
            for (const key in seen) {
                if (lower.includes(key) || key.includes(lower)) {
                    already = true;
                    break;
                }
            }
            if (!already) {
                seen[lower] = true;
                out.push({ appId: aid, toplevel: t, pinned: false });
            }
        }
        return out;
    }

    function launchOrActivate(appData: var): void {
        if (appData && appData.toplevel) {
            if (appData.toplevel.minimized) {
                appData.toplevel.minimized = false;
            }
            appData.toplevel.activate();
            return;
        }
        const id = appData ? appData.appId : "";
        if (!id) return;
        const entry = DesktopEntries.heuristicLookup(id);
        if (entry) entry.execute();
        else Quickshell.execDetached([id]);
    }

    function fallbackGlyphFor(appId: string): string {
        const lower = (appId || "").toLowerCase();
        if (lower.includes("foot") || lower.includes("term") || lower.includes("alacritty") || lower.includes("kitty")) return "terminal";
        if (lower.includes("nautilus") || lower.includes("thunar") || lower.includes("dolphin") || lower.includes("files")) return "folder";
        if (lower.includes("firefox") || lower.includes("chrome") || lower.includes("brave") || lower.includes("browser")) return "language";
        if (lower.includes("code") || lower.includes("vim") || lower.includes("editor")) return "code";
        return "web_asset";
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: rail.updateClock()
    }

    // Background Right-Click Catcher on LeftRail
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: (mouse) => {
            ShellState.openContextMenu(rail.modelData.name || "", 12, mouse.y, "rail", null);
        }
    }

    // Inner viewport hairline (stops 60px from bottom bezel so PowerCornerButton curve connects cleanly)
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 18
        anchors.bottomMargin: 60
        width: 1
        color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 10
        anchors.bottomMargin: 66
        spacing: rail.leftDockActive ? 6 : 10

        // Top: Workspace Overview Trigger
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 11
            color: ovBtnMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
            YohakuGlyph {
                anchors.centerIn: parent
                icon: "space_dashboard"
                size: 17
                color: ovBtnMa.containsMouse ? Theme.primary : Theme.fgOnSurfaceVariant
            }
            MouseArea {
                id: ovBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: MangoIpc.toggleOverview()
            }
        }

        // Workspace Pills 1..6 (slightly more compact when Left Dock is infused into LeftRail)
        Column {
            visible: Theme.showWorkspaces
            Layout.alignment: Qt.AlignHCenter
            spacing: rail.leftDockActive ? 4 : 6

            Repeater {
                model: MangoIpc.tags.slice(0, Theme.workspaceCount)
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isActive: modelData.is_active === true
                    readonly property bool hasClients: (modelData.client_count || 0) > 0

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: rail.leftDockActive ? 30 : 28
                    height: isActive ? (rail.leftDockActive ? 24 : 30) : (rail.leftDockActive ? 19 : 24)
                    radius: 9
                    color: isActive
                           ? Theme.primary
                           : (wsRailMa.containsMouse ? Theme.surfaceHighest
                                                    : (hasClients ? Theme.surfaceHigh : Theme.surfaceContainer))

                    Behavior on height { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        anchors.centerIn: parent
                        text: String(modelData.index)
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.weight: isActive ? Font.Bold : Font.Medium
                        color: isActive ? Theme.fgOnPrimary : (hasClients ? Theme.fgOnSurface : Theme.fgOnSurfaceVariant)
                    }

                    MouseArea {
                        id: wsRailMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MangoIpc.switchTag(modelData.index)
                    }
                }
            }

            // Dynamic Add / Remove Workspace controls (1..9)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3

                Rectangle {
                    visible: Theme.workspaceCount < 9
                    width: Theme.workspaceCount > 1 ? 14 : 26
                    height: 16
                    radius: 6
                    color: addWsMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: Theme.primary
                    }
                    MouseArea {
                        id: addWsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.setSetting("shell.workspaceCount", Theme.workspaceCount + 1)
                    }
                }

                Rectangle {
                    visible: Theme.workspaceCount > 1
                    width: 14
                    height: 16
                    radius: 6
                    color: remWsMa.containsMouse ? Theme.colorWithAlpha(Theme.error, 0.22) : Theme.surfaceContainer
                    Text {
                        anchors.centerIn: parent
                        text: "–"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: remWsMa.containsMouse ? Theme.error : Theme.fgOnSurfaceVariant
                    }
                    MouseArea {
                        id: remWsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nextCount = Math.max(1, Theme.workspaceCount - 1);
                            if (MangoIpc.activeTagIndex > nextCount) {
                                MangoIpc.switchTag(nextCount);
                            }
                            Theme.setSetting("shell.workspaceCount", nextCount);
                        }
                    }
                }
            }
        }

        // ============================================================
        // INFUSED LEFT DOCK (active when shell.dockPosition === "left")
        // ============================================================
        Column {
            visible: rail.leftDockActive
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 26; height: 1
                color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)
            }

            // Apps Launcher Tile
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34; height: 34; radius: 11
                color: ShellState.drawerOpen ? Qt.darker(Theme.primary, 1.08) : Theme.primary
                scale: lAppsMa.containsMouse ? 1.06 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                YohakuGlyph { anchors.centerIn: parent; icon: "apps"; size: 18; color: Theme.fgOnPrimary }
                MouseArea {
                    id: lAppsMa
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleDrawer()
                }
            }

            // Vertical Pinned + Running Apps
            Repeater {
                model: rail.dockAppsModel
                delegate: Item {
                    id: leftAppDel
                    required property var modelData
                    readonly property var entry: DesktopEntries.heuristicLookup(modelData.appId)
                    readonly property bool active: modelData.toplevel !== null
                    readonly property bool isMinimized: modelData.toplevel ? modelData.toplevel.minimized === true : false
                    readonly property string iconSource: entry && entry.icon ? Quickshell.iconPath(entry.icon, true) : ""

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40; height: 34

                    // Active running indicator pill along left border
                    Rectangle {
                        visible: active
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: isMinimized ? 7 : 15
                        radius: 2
                        color: isMinimized ? Theme.secondary : Theme.primary
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        width: 34; height: 34; radius: 11
                        color: active
                               ? Theme.colorWithAlpha(Theme.primary, 0.16)
                               : (lAppMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                        border.width: active ? 1 : 0
                        border.color: Theme.colorWithAlpha(Theme.primary, 0.45)
                        scale: lAppMa.containsMouse ? 1.06 : 1.0
                        Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                        IconImage {
                            visible: iconSource !== ""
                            anchors.centerIn: parent
                            implicitSize: 20
                            source: iconSource
                        }

                        YohakuGlyph {
                            visible: iconSource === ""
                            anchors.centerIn: parent
                            icon: rail.fallbackGlyphFor(modelData.appId)
                            size: 17
                            color: active ? Theme.primary : Theme.fgOnSurface
                        }
                    }

                    PopupWindow {
                        visible: lAppMa.containsMouse
                        anchor.item: leftAppDel
                        anchor.edges: Edges.Right | Edges.VCenter
                        anchor.gravity: Edges.Right | Edges.VCenter
                        implicitWidth: lTipTxt.implicitWidth + 18
                        implicitHeight: 26
                        color: "transparent"
                        Rectangle {
                            anchors.fill: parent; radius: Theme.radiusPill; color: Theme.inverseSurface
                            Text {
                                id: lTipTxt
                                anchors.centerIn: parent
                                text: modelData.toplevel && modelData.toplevel.title ? modelData.toplevel.title : (entry ? entry.name : modelData.appId)
                                font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnInverseSurface
                            }
                        }
                    }

                    MouseArea {
                        id: lAppMa
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                const pt = mapToItem(rail.contentItem, mouse.x, mouse.y);
                                ShellState.openContextMenu(rail.modelData.name || "", 12, pt.y, "dockApp", modelData);
                            } else {
                                rail.launchOrActivate(modelData);
                            }
                        }
                    }
                }
            }

            // Quick Settings & Move Dock Back to Bottom Notch
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: false
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34; height: 30; radius: 10
                color: lSetMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                YohakuGlyph { anchors.centerIn: parent; icon: "settings"; size: 16; color: Theme.fgOnSurface }
                MouseArea {
                    id: lSetMa
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Theme.openSettingsHub()
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34; height: 28; radius: 10
                color: lMoveMa.containsMouse ? Theme.colorWithAlpha(Theme.primary, 0.22) : Theme.surfaceContainer
                YohakuGlyph { anchors.centerIn: parent; icon: "dock_to_bottom"; size: 16; color: Theme.primary }
                PopupWindow {
                    visible: lMoveMa.containsMouse
                    anchor.item: parent
                    anchor.edges: Edges.Right | Edges.VCenter
                    anchor.gravity: Edges.Right | Edges.VCenter
                    implicitWidth: lMvTip.implicitWidth + 18
                    implicitHeight: 26
                    color: "transparent"
                    Rectangle {
                        anchors.fill: parent; radius: Theme.radiusPill; color: Theme.inverseSurface
                        Text { id: lMvTip; anchors.centerIn: parent; text: "Move Dock to Bottom Notch"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnInverseSurface }
                    }
                }
                MouseArea {
                    id: lMoveMa
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Theme.toggleDockPosition()
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 26; height: 1
                color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)
            }
        }

        // Center Zone: Rotated Dynamic Time Greeting & Customizable Quote
        Item {
            id: greetingSlot
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                id: railGreetingLbl
                visible: Theme.showGreeting && greetingSlot.height >= 48
                anchors.centerIn: parent
                width: Math.max(40, greetingSlot.height - 16)
                horizontalAlignment: Text.AlignHCenter
                rotation: -90
                text: rail.greetingBannerText
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1.1
                color: railGreetMa.containsMouse ? Theme.primary : Theme.fgOnSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            MouseArea {
                id: railGreetMa
                anchors.fill: parent
                visible: Theme.showGreeting && greetingSlot.height >= 48
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        const pt = mapToItem(rail.contentItem, mouse.x, mouse.y);
                        ShellState.openContextMenu(rail.modelData.name || "", 12, pt.y, "rail", null);
                    } else {
                        Theme.openSettingsHub("shell");
                    }
                }
            }
        }

        // Bottom Stack: System Tray + Stacked Vertical Clock (above PowerCornerButton)
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            Column {
                visible: SystemTray.items.values.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Repeater {
                    model: SystemTray.items
                    delegate: Item {
                        id: railTrayDel
                        required property var modelData
                        width: 26; height: 26
                        anchors.horizontalCenter: parent.horizontalCenter

                        Image {
                            anchors.centerIn: parent
                            width: 16; height: 16
                            source: modelData.icon
                            fillMode: Image.PreserveAspectFit
                        }

                        QsMenuAnchor {
                            id: railTrayMenu
                            anchor.item: railTrayDel
                            menu: modelData.menu
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                    railTrayMenu.open();
                                } else {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            // Caelestia Vertical Time Stack + Unread Notifications Badge
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 32
                height: 44
                radius: 11
                color: ShellState.notificationsOpen || railClkMa.containsMouse ? Theme.surfaceHigh : "transparent"

                Rectangle {
                    visible: ShellState.unreadNotificationCount > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 3
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.primary
                    z: 2
                }

                Column {
                    anchors.centerIn: parent
                    spacing: -2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: rail.hourText
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: Theme.fgOnSurface
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: rail.minText
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.primary
                    }
                }

                MouseArea {
                    id: railClkMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleNotifications()
                }
            }
        }
    }

    // Floating Hover Preview Pill for long quotes / quick customize cue
    PopupWindow {
        visible: Theme.showGreeting && railGreetMa.containsMouse && greetingSlot.height >= 48
        anchor.item: greetingSlot
        anchor.edges: Edges.Right | Edges.VCenter
        anchor.gravity: Edges.Right | Edges.VCenter
        implicitWidth: greetTipTxt.implicitWidth + 24
        implicitHeight: 32
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPill
            color: Theme.colorWithAlpha(Theme.inverseSurface, 0.94)
            Text {
                id: greetTipTxt
                anchors.centerIn: parent
                text: `${rail.greetingBannerText}  ·  Click to edit`
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.fgOnInverseSurface
            }
        }
    }
}
