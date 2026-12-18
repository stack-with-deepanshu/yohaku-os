import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../services"
import "widgets"

// Interactive Desktop Surface (WlrLayer.Bottom):
// Hosts movable ~/Desktop folders & files, right-click desktop menu triggers, and the movable System Monitor widget.
// Sits strictly inside the Caelestia frame viewport and cleanly behind all application windows.
PanelWindow {
    id: desktopWin

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "yohaku-desktop"
    WlrLayershell.keyboardFocus: desktopWin.selectedEntryName !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: 36
        bottom: 8
        left: Theme.leftRailWidth
        right: 8
    }

    color: "transparent"

    property string selectedEntryName: ""

    readonly property int bottomSafeClearance: (Theme.dockPosition === "bottom" && !Theme.dockAutoHide) ? (Theme.dockIconSize + 28) : 16

    function defaultPosFor(idx: int): var {
        const colW = 104;
        const rowH = 106;
        const topPad = 20;
        const leftPad = 20;
        const usableH = Math.max(rowH, desktopRoot.height - topPad - desktopWin.bottomSafeClearance);
        const rowsPerCol = Math.max(1, Math.floor(usableH / rowH));
        const col = Math.floor(idx / rowsPerCol);
        const row = idx % rowsPerCol;
        return {
            x: leftPad + col * colW,
            y: topPad + row * rowH
        };
    }

    function resolvedEntryX(name: string, idx: int): real {
        const saved = Theme.desktopIconPositions ? Theme.desktopIconPositions[name] : null;
        const rawX = (saved && saved.x !== undefined) ? Number(saved.x) : defaultPosFor(idx).x;
        const maxX = Math.max(12, desktopRoot.width - 96);
        return Math.max(12, Math.min(maxX, rawX));
    }

    function resolvedEntryY(name: string, idx: int): real {
        const saved = Theme.desktopIconPositions ? Theme.desktopIconPositions[name] : null;
        const rawY = (saved && saved.y !== undefined) ? Number(saved.y) : defaultPosFor(idx).y;
        const maxY = Math.max(12, desktopRoot.height - 98 - desktopWin.bottomSafeClearance);
        return Math.max(12, Math.min(maxY, rawY));
    }

    function saveEntryPosition(name: string, nx: real, ny: real): void {
        const copy = Object.assign({}, Theme.desktopIconPositions || {});
        copy[name] = { x: Math.round(nx), y: Math.round(ny) };
        Theme.setSetting("shell.desktopIconPositions", copy);
    }

    function resolvedSysmonX(): real {
        const w = sysmonCard.implicitWidth;
        const defX = Math.max(14, desktopRoot.width - w - 18);
        const raw = Theme.sysmonX >= 0 ? Theme.sysmonX : defX;
        return Math.max(10, Math.min(Math.max(10, desktopRoot.width - w - 10), raw));
    }

    function resolvedSysmonY(): real {
        const h = sysmonCard.implicitHeight;
        const raw = Theme.sysmonY >= 0 ? Theme.sysmonY : 16;
        return Math.max(10, Math.min(Math.max(10, desktopRoot.height - h - desktopWin.bottomSafeClearance), raw));
    }

    Item {
        id: desktopRoot
        anchors.fill: parent
        focus: true

        function selectedEntryObj(): var {
            if (!desktopWin.selectedEntryName) return null;
            const list = DesktopItems.entries || [];
            for (let i = 0; i < list.length; ++i) {
                if (list[i].name === desktopWin.selectedEntryName) return list[i];
            }
            return null;
        }

        Keys.onSpacePressed: (event) => {
            const entry = selectedEntryObj();
            if (entry) {
                DesktopItems.previewEntry(entry.path);
                event.accepted = true;
            }
        }
        Keys.onReturnPressed: (event) => {
            const entry = selectedEntryObj();
            if (entry) {
                DesktopItems.openEntry(entry.path);
                event.accepted = true;
            }
        }
        Keys.onDeletePressed: (event) => {
            const entry = selectedEntryObj();
            if (entry) {
                DesktopItems.trashEntry(entry.name);
                desktopWin.selectedEntryName = "";
                event.accepted = true;
            }
        }
        Keys.onEscapePressed: (event) => {
            desktopWin.selectedEntryName = "";
            event.accepted = true;
        }

        // Desktop Empty-Space Left/Right Click Catcher
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                desktopWin.selectedEntryName = "";
                if (mouse.button === Qt.RightButton) {
                    ShellState.openContextMenu(desktopWin.modelData.name || "", mouse.x, mouse.y, "desktop", null);
                } else {
                    ShellState.closeAllPopups();
                }
            }
        }

        // ~/Desktop Folders & Files (Movable, Double-Click Open, Right-Click Menu)
        Repeater {
            model: Theme.showDesktopIcons ? DesktopItems.entries : []
            delegate: Item {
                id: iconTile
                required property var modelData
                required property int index

                readonly property bool selected: desktopWin.selectedEntryName === modelData.name
                readonly property string extLower: (modelData.ext || "").toLowerCase()
                readonly property bool isImageFile: !modelData.isDir && (
                    extLower === ".png" || extLower === ".jpg" || extLower === ".jpeg" ||
                    extLower === ".webp" || extLower === ".gif" || extLower === ".svg")
                readonly property string extBadge: modelData.isDir ? "" : (extLower.startsWith(".") ? extLower.slice(1).toUpperCase().slice(0, 4) : "FILE")
                readonly property color badgeColor: extLower === ".pdf"
                                                    ? "#F43F5E"
                                                    : (extLower === ".csv" || extLower === ".xlsx" || extLower === ".xls"
                                                       ? "#10B981"
                                                       : (extLower === ".sh" || extLower === ".py" || extLower === ".js" || extLower === ".json"
                                                          ? "#F59E0B"
                                                          : Theme.primary))

                width: 88
                height: 96
                x: iconMa.drag.active ? x : desktopWin.resolvedEntryX(modelData.name, index)
                y: iconMa.drag.active ? y : desktopWin.resolvedEntryY(modelData.name, index)

                property real pressStartX: x
                property real pressStartY: y

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: selected
                           ? Theme.colorWithAlpha(Theme.primary, 0.24)
                           : (iconMa.containsMouse ? Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.26 : 0.42) : "transparent")
                    border.width: selected || iconMa.containsMouse ? 1 : 0
                    border.color: selected
                                  ? Theme.primary
                                  : Theme.colorWithAlpha(Theme.outlineVariant, 0.65)
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 10
                    spacing: 5

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48
                        height: 44

                        // Theme-reactive vector Folder icon (no static IconTheme lock)
                        Item {
                            visible: modelData.isDir
                            anchors.centerIn: parent
                            width: 46
                            height: 38

                            // Rear folder tab
                            Rectangle {
                                x: 0; y: 0
                                width: 22; height: 14
                                radius: 5
                                color: Theme.isDark ? Qt.darker(Theme.primaryContainer, 1.15) : Qt.darker(Theme.primary, 1.25)
                            }
                            Rectangle {
                                x: 0; y: 5
                                width: parent.width; height: 18
                                radius: 7
                                color: Theme.isDark ? Qt.darker(Theme.primaryContainer, 1.15) : Qt.darker(Theme.primary, 1.25)
                            }
                            // Front folder face synced cleanly to Theme.primary palette
                            Rectangle {
                                x: 0; y: 9
                                width: parent.width
                                height: parent.height - 9
                                radius: 8
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Theme.isDark ? Qt.lighter(Theme.primaryContainer, 1.25) : Theme.primary }
                                    GradientStop { position: 1.0; color: Theme.isDark ? Theme.primaryContainer : Qt.darker(Theme.primary, 1.12) }
                                }
                                border.width: 1
                                border.color: Theme.colorWithAlpha(Theme.isDark ? Theme.primary : "#FFFFFF", 0.45)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    anchors.topMargin: 2
                                    height: 1
                                    color: Theme.colorWithAlpha("#FFFFFF", 0.32)
                                }
                            }
                        }

                        // Real image thumbnail for screenshots & pictures
                        Rectangle {
                            visible: !modelData.isDir && iconTile.isImageFile
                            anchors.centerIn: parent
                            width: 44
                            height: 38
                            radius: 8
                            color: Theme.surfaceContainer
                            border.width: 1
                            border.color: Theme.colorWithAlpha(Theme.primary, 0.45)
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 1
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize: Qt.size(64, 64)
                                source: iconTile.isImageFile ? ("file://" + modelData.path) : ""
                            }
                        }

                        // Sleek Theme-reactive document card with type badge for PDF / Text / CSV / Code files
                        Rectangle {
                            visible: !modelData.isDir && !iconTile.isImageFile
                            anchors.centerIn: parent
                            width: 34
                            height: 40
                            radius: 7
                            color: Theme.isDark ? Theme.surfaceContainer : Theme.surfaceLowest
                            border.width: 1
                            border.color: selected ? Theme.primary : Theme.outlineVariant

                            // Top-right corner accent fold
                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: 10; height: 10
                                radius: 2
                                color: Theme.colorWithAlpha(iconTile.badgeColor, 0.25)
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                anchors.topMargin: 9
                                spacing: 3

                                Rectangle {
                                    width: parent.width * 0.72; height: 2; radius: 1
                                    color: Theme.colorWithAlpha(Theme.fgOnSurfaceVariant, 0.55)
                                }
                                Rectangle {
                                    width: parent.width; height: 2; radius: 1
                                    color: Theme.colorWithAlpha(Theme.fgOnSurfaceVariant, 0.38)
                                }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                width: Math.min(parent.width - 6, extBadgeTxt.implicitWidth + 8)
                                height: 12
                                radius: 4
                                color: iconTile.badgeColor

                                Text {
                                    id: extBadgeTxt
                                    anchors.centerIn: parent
                                    text: iconTile.extBadge
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.weight: Font.Bold
                                    color: "#FFFFFF"
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, labelTxt.implicitWidth + 10)
                        height: labelTxt.implicitHeight + 4
                        radius: 6
                        color: selected
                               ? Theme.primary
                               : Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.56 : 0.72)

                        Text {
                            id: labelTxt
                            anchors.centerIn: parent
                            width: Math.min(72, implicitWidth)
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.name
                            font.family: Theme.fontUi
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: selected ? Theme.fgOnPrimary : Theme.fgOnSurface
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }
                    }
                }

                MouseArea {
                    id: iconMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    drag.target: iconTile
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 10
                    drag.maximumX: Math.max(10, desktopRoot.width - iconTile.width - 10)
                    drag.minimumY: 10
                    drag.maximumY: Math.max(10, desktopRoot.height - iconTile.height - desktopWin.bottomSafeClearance)

                    onPressed: (mouse) => {
                        desktopWin.selectedEntryName = modelData.name;
                        desktopRoot.forceActiveFocus();
                        iconTile.pressStartX = iconTile.x;
                        iconTile.pressStartY = iconTile.y;
                    }
                    onReleased: {
                        const moved = Math.hypot(iconTile.x - iconTile.pressStartX, iconTile.y - iconTile.pressStartY);
                        if (moved > 5) {
                            desktopWin.saveEntryPosition(modelData.name, iconTile.x, iconTile.y);
                        }
                    }
                    onClicked: (mouse) => {
                        desktopWin.selectedEntryName = modelData.name;
                        if (mouse.button === Qt.RightButton) {
                            const pt = mapToItem(desktopRoot, mouse.x, mouse.y);
                            ShellState.openContextMenu(desktopWin.modelData.name || "", pt.x, pt.y, "desktopEntry", modelData);
                        }
                    }
                    onDoubleClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton) {
                            DesktopItems.openEntry(modelData.path);
                        }
                    }
                }
            }
        }

        // Movable Interactive Desktop System Monitor Card
        Item {
            id: sysmonHost
            visible: Theme.showSystemMonitor
            width: sysmonCard.implicitWidth
            height: sysmonCard.implicitHeight
            x: desktopWin.resolvedSysmonX()
            y: desktopWin.resolvedSysmonY()

            SystemMonitorCard {
                id: sysmonCard
                anchors.fill: parent
                showCloseButton: false
                expanded: true
                dragTarget: sysmonHost
                screenName: desktopWin.modelData.name || ""
                onDragFinished: (nx, ny) => {
                    Theme.setSetting("shell.sysmonX", Math.round(nx));
                    Theme.setSetting("shell.sysmonY", Math.round(ny));
                }
                onResetPositionRequested: {
                    Theme.setSetting("shell.sysmonX", -1);
                    Theme.setSetting("shell.sysmonY", -1);
                }
            }
        }
    }
}
