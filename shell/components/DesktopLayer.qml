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

                        // Unified Yohaku Icon Pack Folder (auto-synced to active Twilight/Sakura/Mineral/Moss theme)
                        Image {
                            visible: modelData.isDir
                            anchors.centerIn: parent
                            width: 48
                            height: 44
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                            cache: true
                            source: modelData.isDir ? Theme.resolveIconUrl("folder", "places") : ""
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

                        // Unified Yohaku Mimetype Document Icon for PDF / Text / Code / Archive / Media files
                        Image {
                            visible: !modelData.isDir && !iconTile.isImageFile
                            anchors.centerIn: parent
                            width: 42
                            height: 44
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                            cache: true
                            source: (!modelData.isDir && !iconTile.isImageFile)
                                    ? Theme.resolveIconUrl(Theme.resolveMimeIconName(iconTile.extLower), "mimetypes")
                                    : ""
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
