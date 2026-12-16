import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../services"
import "widgets"

// Sleek Concept-matched Bottom Floating Pill Dock nestled seamlessly on top of the Caelestia 8px bottom bezel.
// Uses ExclusionMode.Ignore so it never shifts frame panels; ReserveBottom reserves workspace clearance.
PanelWindow {
    id: dock

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-dock"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }
    margins {
        bottom: 10
    }

    readonly property int slotSize: Math.min(Math.max(Theme.dockIconSize, 30), 46)
    implicitWidth: dockFrame.implicitWidth + 60
    implicitHeight: dockFrame.implicitHeight + 40
    mask: Region { item: dockFrame }
    color: "transparent"

    readonly property var settingsToplevel: {
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; ++i) {
            const aid = (list[i].appId || "").toLowerCase();
            if (aid.includes("yohaku-hub") || aid.includes("org.yohaku.hub") || aid.includes("yohaku-settings")) {
                return list[i];
            }
        }
        return null;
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
        if (entry) {
            entry.execute();
        } else {
            Quickshell.execDetached([id]);
        }
    }

    function fallbackGlyphFor(appId: string): string {
        const lower = (appId || "").toLowerCase();
        if (lower.includes("foot") || lower.includes("term") || lower.includes("alacritty") || lower.includes("kitty")) return "terminal";
        if (lower.includes("nautilus") || lower.includes("thunar") || lower.includes("dolphin") || lower.includes("files")) return "folder";
        if (lower.includes("firefox") || lower.includes("chrome") || lower.includes("brave") || lower.includes("browser")) return "language";
        if (lower.includes("code") || lower.includes("vim") || lower.includes("editor")) return "code";
        return "web_asset";
    }

    Rectangle {
        id: dockFrame
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        // Centered within inner Caelestia viewport [46 .. W-8] -> +(46-8)/2 = +19px
        anchors.horizontalCenterOffset: 19
        implicitWidth: dockRow.implicitWidth + 18
        implicitHeight: dock.slotSize + 14
        radius: 16
        color: Theme.colorWithAlpha(Theme.surfaceLow, 0.92)
        border.width: 1
        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            // Zone 1: Pinned + Live Open / Minimized Applications
            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: dock.dockAppsModel
                    delegate: Item {
                        required property var modelData
                        readonly property var entry: DesktopEntries.heuristicLookup(modelData.appId)
                        readonly property bool active: modelData.toplevel !== null
                        readonly property bool isMinimized: modelData.toplevel ? modelData.toplevel.minimized === true : false
                        readonly property string iconSource: entry && entry.icon ? Quickshell.iconPath(entry.icon, true) : ""

                        width: dock.slotSize + 2
                        height: dock.slotSize + 6

                        Rectangle {
                            visible: appMa.containsMouse
                            anchors.bottom: tileRect.top
                            anchors.bottomMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: tipText.implicitWidth + 16
                            height: 24
                            radius: Theme.radiusPill
                            color: Theme.inverseSurface
                            z: 10

                            Text {
                                id: tipText
                                anchors.centerIn: parent
                                text: modelData.toplevel && modelData.toplevel.title
                                      ? modelData.toplevel.title
                                      : (entry ? entry.name : modelData.appId)
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Theme.fgOnInverseSurface
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 180)
                            }
                        }

                        Rectangle {
                            id: tileRect
                            width: dock.slotSize
                            height: dock.slotSize
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            radius: 11
                            color: active
                                   ? Theme.colorWithAlpha(Theme.primary, 0.16)
                                   : (appMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                            border.width: active ? 1 : 0
                            border.color: Theme.colorWithAlpha(Theme.primary, 0.45)

                            transform: Translate {
                                y: appMa.containsMouse ? -4 : 0
                                Behavior on y { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }
                            }
                            scale: appMa.containsMouse ? 1.06 : 1.0
                            Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                            IconImage {
                                visible: iconSource !== ""
                                anchors.centerIn: parent
                                implicitSize: Math.round(dock.slotSize * 0.58)
                                source: iconSource
                            }

                            YohakuGlyph {
                                visible: iconSource === ""
                                anchors.centerIn: parent
                                icon: dock.fallbackGlyphFor(modelData.appId)
                                size: 18
                                color: active ? Theme.primary : Theme.fgOnSurface
                            }
                        }

                        Rectangle {
                            visible: active
                            width: isMinimized ? 7 : 14
                            height: 3
                            radius: 2
                            color: isMinimized ? Theme.secondary : Theme.primary
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                        }

                        MouseArea {
                            id: appMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dock.launchOrActivate(modelData)
                        }
                    }
                }
            }

            Rectangle { width: 1; height: 22; color: Theme.colorWithAlpha(Theme.outlineVariant, 0.7); anchors.verticalCenter: parent.verticalCenter }

            // Zone 2: Compact Accent Apps Launchpad Pill (matches Concept #1 center pill)
            Rectangle {
                id: appsBtn
                height: dock.slotSize
                width: appsInner.implicitWidth + 22
                radius: 11
                color: ShellState.drawerOpen ? Qt.darker(Theme.primary, 1.08) : Theme.primary
                anchors.verticalCenter: parent.verticalCenter

                transform: Translate {
                    y: appsMa.containsMouse ? -3 : 0
                    Behavior on y { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }
                }
                scale: appsMa.containsMouse ? 1.04 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                Row {
                    id: appsInner
                    anchors.centerIn: parent
                    spacing: 6

                    YohakuGlyph { icon: "apps"; size: 16; color: Theme.fgOnPrimary; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "Apps"
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.fgOnPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: appsMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleDrawer()
                }
            }

            Rectangle { width: 1; height: 22; color: Theme.colorWithAlpha(Theme.outlineVariant, 0.7); anchors.verticalCenter: parent.verticalCenter }

            // Zone 3: Standalone System Settings & Theme Switch
            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: [
                        { id: "settings", icon: "settings", tip: "System Settings" },
                        { id: "theme", icon: Theme.isDark ? "light_mode" : "dark_mode", tip: Theme.isDark ? "Daylight Mineral" : "Deep Moss" }
                    ]
                    delegate: Item {
                        required property var modelData
                        readonly property bool isSettingsActive: modelData.id === "settings" && dock.settingsToplevel !== null

                        width: dock.slotSize + 2
                        height: dock.slotSize + 6

                        Rectangle {
                            visible: actMa.containsMouse
                            anchors.bottom: actRect.top
                            anchors.bottomMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: actTip.implicitWidth + 16
                            height: 24
                            radius: Theme.radiusPill
                            color: Theme.inverseSurface
                            z: 10

                            Text {
                                id: actTip
                                anchors.centerIn: parent
                                text: modelData.tip
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnInverseSurface
                            }
                        }

                        Rectangle {
                            id: actRect
                            width: dock.slotSize
                            height: dock.slotSize
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            radius: 11
                            color: isSettingsActive
                                   ? Theme.colorWithAlpha(Theme.primary, 0.16)
                                   : (actMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                            border.width: isSettingsActive ? 1 : 0
                            border.color: Theme.colorWithAlpha(Theme.primary, 0.45)

                            transform: Translate {
                                y: actMa.containsMouse ? -4 : 0
                                Behavior on y { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }
                            }
                            scale: actMa.containsMouse ? 1.06 : 1.0
                            Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                            YohakuGlyph {
                                anchors.centerIn: parent
                                icon: modelData.icon
                                size: 18
                                color: isSettingsActive ? Theme.primary : Theme.fgOnSurface
                            }
                        }

                        Rectangle {
                            visible: isSettingsActive
                            width: (dock.settingsToplevel && dock.settingsToplevel.minimized) ? 7 : 14
                            height: 3
                            radius: 2
                            color: (dock.settingsToplevel && dock.settingsToplevel.minimized) ? Theme.secondary : Theme.primary
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                        }

                        MouseArea {
                            id: actMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "settings") {
                                    if (dock.settingsToplevel) {
                                        if (dock.settingsToplevel.minimized) {
                                            dock.settingsToplevel.minimized = false;
                                        }
                                        dock.settingsToplevel.activate();
                                    } else {
                                        Theme.openSettingsHub();
                                    }
                                } else {
                                    Theme.toggleTheme();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
