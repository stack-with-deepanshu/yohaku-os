import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../services"
import "widgets"

// Infused Bottom Bezel Notch Dock:
// Molds directly upward out of the 8px Caelestia bottom border with organic concave fillets (zero detached gap).
// Automatically hides when the user moves the Dock into the Left Sidebar (`shell.dockPosition === "left"`).
PanelWindow {
    id: dock

    required property var modelData
    screen: modelData
    visible: Theme.dockPosition !== "left"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-dock"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }
    margins {
        bottom: 0
    }

    readonly property int slotSize: Math.min(Math.max(Theme.dockIconSize, 30), 46)
    readonly property int earW: 16
    readonly property int bezelH: 8
    readonly property int notchWidth: dockRow.implicitWidth + 24
    readonly property int notchHeight: slotSize + 20

    implicitWidth: notchWidth + earW * 2 + 40
    implicitHeight: notchHeight + 24
    mask: Region { item: notchMask }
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

    // Visual Caelestia Bottom-Border Infused Notch + Concave Left/Right Bezels
    Item {
        id: dockShell
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: Math.round((Theme.leftRailWidth - 8) / 2)
        width: dock.notchWidth + dock.earW * 2
        height: dock.notchHeight

        // Hit-test mask hugs the convex notch cleanly (concave corners stay pass-through)
        Item {
            id: notchMask
            x: dock.earW
            y: 0
            width: dock.notchWidth
            height: dock.notchHeight
        }

        // Right-click anywhere on empty dock notch area
        MouseArea {
            anchors.fill: notchMask
            acceptedButtons: Qt.RightButton
            onClicked: (mouse) => {
                const approxX = Math.round(dock.screen.width * 0.5 - Theme.leftRailWidth - 60);
                const approxY = Math.round(dock.screen.height - 230);
                ShellState.openContextMenu(dock.modelData.name || "", approxX, approxY, "dock", null);
            }
        }

        Canvas {
            id: notchCanvas
            anchors.fill: parent

            readonly property color fillCol: Theme.surfaceLow
            readonly property color lineCol: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
            readonly property int nw: dock.notchWidth
            readonly property int nh: dock.notchHeight

            onFillColChanged: requestPaint()
            onLineColChanged: requestPaint()
            onNwChanged: requestPaint()
            onNhChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                const ew = dock.earW;
                const bh = dock.bezelH;
                const r = 16;
                const baseY = h - bh;

                ctx.reset();
                ctx.fillStyle = fillCol.toString();
                ctx.strokeStyle = lineCol.toString();
                ctx.lineWidth = 1;

                // Continuous notch shape grounded flush onto bottom bezel (0..w at y=h)
                ctx.beginPath();
                ctx.moveTo(0, h);
                ctx.lineTo(0, baseY);
                ctx.bezierCurveTo(ew * 0.72, baseY, ew, baseY - ew * 0.72, ew, Math.min(baseY - 4, r + 4));
                ctx.lineTo(ew, r);
                ctx.quadraticCurveTo(ew, 0, ew + r, 0);
                ctx.lineTo(w - ew - r, 0);
                ctx.quadraticCurveTo(w - ew, 0, w - ew, r);
                ctx.lineTo(w - ew, Math.min(baseY - 4, r + 4));
                ctx.bezierCurveTo(w - ew, baseY - ew * 0.72, w - ew * 0.72, baseY, w, baseY);
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fill();

                // Continuous top/corner hairline matching BottomBezel top edge seamlessly
                ctx.beginPath();
                ctx.moveTo(0, baseY + 0.5);
                ctx.bezierCurveTo(ew * 0.72, baseY + 0.5, ew + 0.5, baseY - ew * 0.72, ew + 0.5, Math.min(baseY - 4, r + 4));
                ctx.lineTo(ew + 0.5, r);
                ctx.quadraticCurveTo(ew + 0.5, 0.5, ew + r, 0.5);
                ctx.lineTo(w - ew - r, 0.5);
                ctx.quadraticCurveTo(w - ew - 0.5, 0.5, w - ew - 0.5, r);
                ctx.lineTo(w - ew - 0.5, Math.min(baseY - 4, r + 4));
                ctx.bezierCurveTo(w - ew - 0.5, baseY - ew * 0.72, w - ew * 0.72, baseY + 0.5, w, baseY + 0.5);
                ctx.stroke();
            }
        }

        Row {
            id: dockRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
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
                        readonly property string iconSource: Theme.resolveIconUrl(
                            (entry && entry.icon) ? entry.icon : (modelData.appId || ""),
                            "apps"
                        )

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
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    const approxX = Math.round((dock.screen.width * 0.5) - 100);
                                    const approxY = Math.round(dock.screen.height - 230);
                                    ShellState.openContextMenu(dock.modelData.name || "", approxX, approxY, "dockApp", modelData);
                                } else {
                                    dock.launchOrActivate(modelData);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { width: 1; height: 22; color: Theme.colorWithAlpha(Theme.outlineVariant, 0.7); anchors.verticalCenter: parent.verticalCenter }

            // Zone 2: Accent Apps Launchpad Pill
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

            // Zone 3: System Settings, Theme Toggle & Dock Move Button (Bottom <-> Left Sidebar)
            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: [
                        { id: "notes", icon: "edit_note", tip: "Yohaku Notes" },
                        { id: "clipboard", icon: "content_paste", tip: "Global Clipboard (Super+V)" },
                        { id: "settings", icon: "settings", tip: "System Settings" },
                        { id: "movedock", icon: "dock_to_left", tip: "Move Dock to Left Sidebar" }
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
                                } else if (modelData.id === "notes") {
                                    Quickshell.execDetached(["yohaku", "notes"]);
                                } else if (modelData.id === "clipboard") {
                                    ShellState.toggleClipboard();
                                } else if (modelData.id === "movedock") {
                                    Theme.toggleDockPosition();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
