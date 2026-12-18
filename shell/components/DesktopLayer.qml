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

    property var selectedEntryNames: []
    property bool marqueeActive: false
    property real marqueeStartX: 0
    property real marqueeStartY: 0
    property real marqueeEndX: 0
    property real marqueeEndY: 0
    property var groupDragStarts: ({})
    property string dragAnchorName: ""
    property real groupDeltaX: 0
    property real groupDeltaY: 0

    function isEntrySelected(name: string): bool {
        return selectedEntryNames.indexOf(name) >= 0;
    }

    function selectSingleEntry(name: string): void {
        selectedEntryNames = name ? [name] : [];
    }

    function toggleEntrySelection(name: string): void {
        if (!name) return;
        const arr = selectedEntryNames.slice();
        const idx = arr.indexOf(name);
        if (idx >= 0) arr.splice(idx, 1);
        else arr.push(name);
        selectedEntryNames = arr;
    }

    function selectedEntriesList(): var {
        const list = DesktopItems.entries || [];
        const out = [];
        for (let i = 0; i < list.length; ++i) {
            if (isEntrySelected(list[i].name)) out.push(list[i]);
        }
        return out;
    }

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

    function saveEntryPositionsBatch(posUpdates: var): void {
        const copy = Object.assign({}, Theme.desktopIconPositions || {});
        const keys = Object.keys(posUpdates || {});
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i];
            copy[k] = { x: Math.round(posUpdates[k].x), y: Math.round(posUpdates[k].y) };
        }
        Theme.setSetting("shell.desktopIconPositions", copy);
    }

    function saveEntryPosition(name: string, nx: real, ny: real): void {
        const patch = {};
        patch[name] = { x: nx, y: ny };
        saveEntryPositionsBatch(patch);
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
            const sel = desktopWin.selectedEntriesList();
            return sel.length > 0 ? sel[0] : null;
        }

        function selectedPaths(): var {
            return desktopWin.selectedEntriesList().map(e => e.path);
        }

        Keys.onSpacePressed: (event) => {
            const entry = selectedEntryObj();
            if (entry) {
                DesktopItems.previewEntry(entry.path);
                event.accepted = true;
            }
        }
        Keys.onReturnPressed: (event) => {
            const sel = desktopWin.selectedEntriesList();
            if (sel.length > 0) {
                for (let i = 0; i < sel.length; ++i) {
                    DesktopItems.openEntry(sel[i].path);
                }
                event.accepted = true;
            }
        }
        Keys.onDeletePressed: (event) => {
            if (desktopWin.selectedEntryNames.length > 0) {
                DesktopItems.trashEntries(desktopWin.selectedEntryNames);
                desktopWin.selectedEntryNames = [];
                event.accepted = true;
            }
        }
        Keys.onEscapePressed: (event) => {
            desktopWin.selectedEntryNames = [];
            event.accepted = true;
        }
        Keys.onPressed: (event) => {
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_A) {
                    desktopWin.selectedEntryNames = (DesktopItems.entries || []).map(e => e.name);
                    event.accepted = true;
                } else if (event.key === Qt.Key_C && desktopWin.selectedEntryNames.length > 0) {
                    DesktopItems.copyEntries(selectedPaths());
                    event.accepted = true;
                } else if (event.key === Qt.Key_X && desktopWin.selectedEntryNames.length > 0) {
                    DesktopItems.cutEntries(selectedPaths());
                    event.accepted = true;
                } else if (event.key === Qt.Key_V) {
                    DesktopItems.pasteToDesktop();
                    event.accepted = true;
                }
            }
        }

        // Desktop Empty-Space Left/Right Click + Rubber-Band Marquee Selector
        MouseArea {
            id: bgMa
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (mouse) => {
                desktopRoot.forceActiveFocus();
                if (mouse.button === Qt.LeftButton) {
                    ShellState.closeAllPopups();
                    desktopWin.marqueeStartX = mouse.x;
                    desktopWin.marqueeStartY = mouse.y;
                    desktopWin.marqueeEndX = mouse.x;
                    desktopWin.marqueeEndY = mouse.y;
                    desktopWin.marqueeActive = true;
                    if (!(mouse.modifiers & Qt.ControlModifier)) {
                        desktopWin.selectedEntryNames = [];
                    }
                }
            }
            onPositionChanged: (mouse) => {
                if (!desktopWin.marqueeActive) return;
                desktopWin.marqueeEndX = mouse.x;
                desktopWin.marqueeEndY = mouse.y;
                const rx = Math.min(desktopWin.marqueeStartX, desktopWin.marqueeEndX);
                const ry = Math.min(desktopWin.marqueeStartY, desktopWin.marqueeEndY);
                const rw = Math.abs(desktopWin.marqueeEndX - desktopWin.marqueeStartX);
                const rh = Math.abs(desktopWin.marqueeEndY - desktopWin.marqueeStartY);
                if (rw < 6 && rh < 6) return;
                const list = DesktopItems.entries || [];
                const nextSel = [];
                for (let i = 0; i < list.length; ++i) {
                    const ex = desktopWin.resolvedEntryX(list[i].name, i);
                    const ey = desktopWin.resolvedEntryY(list[i].name, i);
                    const hits = !(ex + 88 < rx || ex > rx + rw || ey + 96 < ry || ey > ry + rh);
                    if (hits) nextSel.push(list[i].name);
                }
                desktopWin.selectedEntryNames = nextSel;
            }
            onReleased: (mouse) => {
                desktopWin.marqueeActive = false;
                if (mouse.button === Qt.RightButton) {
                    desktopWin.selectedEntryNames = [];
                    ShellState.openContextMenu(desktopWin.modelData.name || "", mouse.x, mouse.y, "desktop", null);
                }
            }
        }

        // Rubber-Band Marquee Overlay Rectangle
        Rectangle {
            visible: desktopWin.marqueeActive &&
                     (Math.abs(desktopWin.marqueeEndX - desktopWin.marqueeStartX) > 4 ||
                      Math.abs(desktopWin.marqueeEndY - desktopWin.marqueeStartY) > 4)
            x: Math.min(desktopWin.marqueeStartX, desktopWin.marqueeEndX)
            y: Math.min(desktopWin.marqueeStartY, desktopWin.marqueeEndY)
            width: Math.abs(desktopWin.marqueeEndX - desktopWin.marqueeStartX)
            height: Math.abs(desktopWin.marqueeEndY - desktopWin.marqueeStartY)
            radius: 6
            color: Theme.colorWithAlpha(Theme.primary, 0.16)
            border.width: 1
            border.color: Theme.primary
            z: 50
        }

        // ~/Desktop Folders & Files (Multi-Select, Group Drag, Double-Click Open, Space Preview)
        Repeater {
            model: Theme.showDesktopIcons ? DesktopItems.entries : []
            delegate: Item {
                id: iconTile
                required property var modelData
                required property int index

                readonly property bool selected: desktopWin.isEntrySelected(modelData.name)
                readonly property string extLower: (modelData.ext || "").toLowerCase()
                readonly property bool isImageFile: !modelData.isDir && (
                    extLower === ".png" || extLower === ".jpg" || extLower === ".jpeg" ||
                    extLower === ".webp" || extLower === ".gif" || extLower === ".svg")

                width: 88
                height: 96
                x: iconMa.drag.active
                   ? x
                   : ((selected && desktopWin.dragAnchorName !== "" && desktopWin.dragAnchorName !== modelData.name && desktopWin.groupDragStarts[modelData.name])
                      ? Math.max(10, Math.min(desktopRoot.width - width - 10, desktopWin.groupDragStarts[modelData.name].x + desktopWin.groupDeltaX))
                      : desktopWin.resolvedEntryX(modelData.name, index))
                y: iconMa.drag.active
                   ? y
                   : ((selected && desktopWin.dragAnchorName !== "" && desktopWin.dragAnchorName !== modelData.name && desktopWin.groupDragStarts[modelData.name])
                      ? Math.max(10, Math.min(desktopRoot.height - height - desktopWin.bottomSafeClearance, desktopWin.groupDragStarts[modelData.name].y + desktopWin.groupDeltaY))
                      : desktopWin.resolvedEntryY(modelData.name, index))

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
                        desktopRoot.forceActiveFocus();
                        const ctrlHeld = (mouse.modifiers & Qt.ControlModifier) !== 0;
                        if (ctrlHeld) {
                            desktopWin.toggleEntrySelection(modelData.name);
                        } else if (!desktopWin.isEntrySelected(modelData.name)) {
                            desktopWin.selectSingleEntry(modelData.name);
                        }
                        iconTile.pressStartX = iconTile.x;
                        iconTile.pressStartY = iconTile.y;

                        if (desktopWin.isEntrySelected(modelData.name) && desktopWin.selectedEntryNames.length > 1) {
                            const starts = {};
                            const list = DesktopItems.entries || [];
                            for (let i = 0; i < list.length; ++i) {
                                if (desktopWin.isEntrySelected(list[i].name)) {
                                    starts[list[i].name] = {
                                        x: desktopWin.resolvedEntryX(list[i].name, i),
                                        y: desktopWin.resolvedEntryY(list[i].name, i)
                                    };
                                }
                            }
                            desktopWin.groupDragStarts = starts;
                            desktopWin.dragAnchorName = modelData.name;
                            desktopWin.groupDeltaX = 0;
                            desktopWin.groupDeltaY = 0;
                        } else {
                            desktopWin.dragAnchorName = "";
                        }
                    }
                    onPositionChanged: {
                        if (iconMa.drag.active && desktopWin.dragAnchorName === modelData.name) {
                            desktopWin.groupDeltaX = iconTile.x - iconTile.pressStartX;
                            desktopWin.groupDeltaY = iconTile.y - iconTile.pressStartY;
                        }
                    }
                    onReleased: {
                        const moved = Math.hypot(iconTile.x - iconTile.pressStartX, iconTile.y - iconTile.pressStartY);
                        if (moved > 5) {
                            if (desktopWin.dragAnchorName === modelData.name && desktopWin.selectedEntryNames.length > 1) {
                                const updates = {};
                                const keys = Object.keys(desktopWin.groupDragStarts);
                                for (let i = 0; i < keys.length; ++i) {
                                    const k = keys[i];
                                    const s = desktopWin.groupDragStarts[k];
                                    updates[k] = {
                                        x: Math.max(10, Math.min(desktopRoot.width - iconTile.width - 10, s.x + (iconTile.x - iconTile.pressStartX))),
                                        y: Math.max(10, Math.min(desktopRoot.height - iconTile.height - desktopWin.bottomSafeClearance, s.y + (iconTile.y - iconTile.pressStartY)))
                                    };
                                }
                                desktopWin.dragAnchorName = "";
                                desktopWin.groupDeltaX = 0;
                                desktopWin.groupDeltaY = 0;
                                desktopWin.saveEntryPositionsBatch(updates);
                            } else {
                                desktopWin.saveEntryPosition(modelData.name, iconTile.x, iconTile.y);
                            }
                        } else {
                            desktopWin.dragAnchorName = "";
                            desktopWin.groupDeltaX = 0;
                            desktopWin.groupDeltaY = 0;
                        }
                    }
                    onClicked: (mouse) => {
                        const ctrlHeld = (mouse.modifiers & Qt.ControlModifier) !== 0;
                        if (mouse.button === Qt.RightButton) {
                            if (!desktopWin.isEntrySelected(modelData.name)) {
                                desktopWin.selectSingleEntry(modelData.name);
                            }
                            const pt = mapToItem(desktopRoot, mouse.x, mouse.y);
                            const selObjs = desktopWin.selectedEntriesList();
                            const ctxPayload = selObjs.length > 1
                                ? Object.assign({}, modelData, { selectedEntries: selObjs })
                                : modelData;
                            ShellState.openContextMenu(desktopWin.modelData.name || "", pt.x, pt.y, "desktopEntry", ctxPayload);
                        } else if (!ctrlHeld && desktopWin.selectedEntryNames.length > 1 && desktopWin.isEntrySelected(modelData.name)) {
                            desktopWin.selectSingleEntry(modelData.name);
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
