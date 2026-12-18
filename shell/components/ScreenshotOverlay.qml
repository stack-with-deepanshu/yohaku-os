import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../services"
import "widgets"

// Built-in YohakuOS Interactive Screenshot Studio (macOS Cmd+Shift+5 style):
// Drag anywhere to select a precise region, or capture Full Screen / 3s Delayed / Copy to Clipboard / Open Folder.
PanelWindow {
    id: shotWin

    required property var modelData
    screen: modelData

    readonly property bool isTargetScreen: ShellState.screenshotScreenName === "" || ShellState.screenshotScreenName === (modelData.name || "")
    visible: ShellState.screenshotOpen && isTargetScreen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-screenshot"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    property bool hasSelection: false
    property bool draggingNew: false
    property real dragStartX: 0
    property real dragStartY: 0
    property real boxX: 0
    property real boxY: 0
    property real boxW: 0
    property real boxH: 0
    property string pendingMode: "full"
    property string pendingRegion: ""
    property int countdownLeft: 0

    readonly property int selX: Math.round(boxX)
    readonly property int selY: Math.round(boxY)
    readonly property int selW: Math.round(boxW)
    readonly property int selH: Math.round(boxH)

    onVisibleChanged: {
        if (visible) {
            hasSelection = false;
            draggingNew = false;
            boxX = 0;
            boxY = 0;
            boxW = 0;
            boxH = 0;
            countdownLeft = 0;
            rootFocus.forceActiveFocus();
        }
    }

    function beginCapture(mode: string): void {
        if (mode === "region" && hasSelection && selW >= 12 && selH >= 12) {
            const ox = Math.round((shotWin.modelData.x || 0) + selX);
            const oy = Math.round((shotWin.modelData.y || 0) + selY);
            pendingRegion = `${ox},${oy} ${selW}x${selH}`;
        } else {
            pendingRegion = "";
        }
        pendingMode = mode;
        if (mode === "delay") {
            countdownLeft = 3;
            delayCountdownTimer.restart();
            return;
        }
        ShellState.screenshotOpen = false;
        shotWin.runCaptureNow();
    }

    function runCaptureNow(): void {
        const dirRaw = Theme.screenshotDir || "~/Pictures/Screenshots";
        const includeCursor = Theme.screenshotIncludeCursor ? "1" : "0";
        const copyClip = Theme.screenshotCopyClipboard ? "1" : "0";
        const outputName = shotWin.modelData.name || "";
        const reg = pendingRegion;
        const mode = pendingMode;

        const script = [
            "set -e",
            "sleep 0.25",
            "DIR=\"$1\"",
            "case \"$DIR\" in",
            "  '~') DIR=\"$HOME\" ;;",
            "  '~/'*) DIR=\"$HOME/${DIR#\\~/}\" ;;",
            "esac",
            "mkdir -p \"$DIR\"",
            "if ! command -v grim >/dev/null 2>&1; then",
            "  if command -v notify-send >/dev/null 2>&1; then",
            "    notify-send -u critical 'YohakuOS Screenshot' 'grim is not installed (run: sudo apt install -y grim slurp wl-clipboard)' || true",
            "  fi",
            "  exit 1",
            "fi",
            "OUT=\"$DIR/Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png\"",
            "ARGS=()",
            "[ \"$2\" = \"1\" ] && ARGS+=(\"-c\")",
            "if [ \"$3\" = \"region\" ] && [ -n \"$4\" ]; then",
            "  grim \"${ARGS[@]}\" -g \"$4\" \"$OUT\"",
            "elif [ -n \"$5\" ] && [ \"$3\" = \"screen\" ]; then",
            "  grim \"${ARGS[@]}\" -o \"$5\" \"$OUT\" || grim \"${ARGS[@]}\" \"$OUT\"",
            "else",
            "  grim \"${ARGS[@]}\" \"$OUT\"",
            "fi",
            "if [ ! -s \"$OUT\" ]; then",
            "  command -v notify-send >/dev/null 2>&1 && notify-send -u critical 'YohakuOS Screenshot' 'Capture failed' || true",
            "  exit 1",
            "fi",
            "if [ \"$6\" = \"1\" ] && command -v wl-copy >/dev/null 2>&1; then",
            "  wl-copy --type image/png < \"$OUT\" || true",
            "fi",
            "if command -v notify-send >/dev/null 2>&1; then",
            "  notify-send -i camera-photo 'YohakuOS Screenshot' \"Saved $(basename \"$OUT\")\" || true",
            "fi",
            "if command -v yohaku >/dev/null 2>&1; then",
            "  yohaku sound screenshot >/dev/null 2>&1 || true",
            "fi",
            "QS_BIN=\"$(command -v qs || command -v quickshell || true)\"",
            "if [ -n \"$QS_BIN\" ]; then",
            "  \"$QS_BIN\" ipc --any-display -p /usr/share/yohaku/shell call yohaku showOsd photo_camera \"Screenshot Saved\" 1.0 >/dev/null 2>&1 || true",
            "fi"
        ].join("\n");

        Quickshell.execDetached(["bash", "-c", script, "bash", dirRaw, includeCursor, mode, reg, outputName, copyClip]);
    }

    Timer {
        id: delayCountdownTimer
        interval: 1000
        repeat: true
        onTriggered: {
            shotWin.countdownLeft = shotWin.countdownLeft - 1;
            if (shotWin.countdownLeft <= 0) {
                delayCountdownTimer.stop();
                ShellState.screenshotOpen = false;
                shotWin.runCaptureNow();
            }
        }
    }

    Item {
        id: rootFocus
        anchors.fill: parent
        Keys.onEscapePressed: {
            delayCountdownTimer.stop();
            ShellState.screenshotOpen = false;
        }
        Keys.onReturnPressed: {
            if (shotWin.hasSelection && shotWin.selW >= 12 && shotWin.selH >= 12) {
                shotWin.beginCapture("region");
            } else {
                shotWin.beginCapture("screen");
            }
        }

        // Full-screen 4-pane cutout dimmer + drag anywhere edge-to-edge to create a new region
        Item {
            id: backdrop
            anchors.fill: parent

            readonly property color dimColor: Qt.rgba(0.03, 0.02, 0.07, shotWin.hasSelection ? 0.44 : 0.34)
            readonly property bool showCutout: shotWin.hasSelection && shotWin.selW >= 4 && shotWin.selH >= 4

            Rectangle {
                anchors.fill: parent
                visible: !backdrop.showCutout
                color: backdrop.dimColor
            }

            Rectangle {
                visible: backdrop.showCutout
                x: 0; y: 0
                width: backdrop.width
                height: Math.max(0, shotWin.selY)
                color: backdrop.dimColor
            }
            Rectangle {
                visible: backdrop.showCutout
                x: 0
                y: shotWin.selY + shotWin.selH
                width: backdrop.width
                height: Math.max(0, backdrop.height - (shotWin.selY + shotWin.selH))
                color: backdrop.dimColor
            }
            Rectangle {
                visible: backdrop.showCutout
                x: 0
                y: shotWin.selY
                width: Math.max(0, shotWin.selX)
                height: Math.max(0, shotWin.selH)
                color: backdrop.dimColor
            }
            Rectangle {
                visible: backdrop.showCutout
                x: shotWin.selX + shotWin.selW
                y: shotWin.selY
                width: Math.max(0, backdrop.width - (shotWin.selX + shotWin.selW))
                height: Math.max(0, shotWin.selH)
                color: backdrop.dimColor
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                onPressed: (mouse) => {
                    if (shotWin.countdownLeft > 0) return;
                    shotWin.draggingNew = true;
                    shotWin.hasSelection = true;
                    shotWin.dragStartX = Math.max(0, Math.min(backdrop.width, mouse.x));
                    shotWin.dragStartY = Math.max(0, Math.min(backdrop.height, mouse.y));
                    shotWin.boxX = shotWin.dragStartX;
                    shotWin.boxY = shotWin.dragStartY;
                    shotWin.boxW = 0;
                    shotWin.boxH = 0;
                }
                onPositionChanged: (mouse) => {
                    if (!shotWin.draggingNew) return;
                    const cx = Math.max(0, Math.min(backdrop.width, mouse.x));
                    const cy = Math.max(0, Math.min(backdrop.height, mouse.y));
                    shotWin.boxX = Math.min(shotWin.dragStartX, cx);
                    shotWin.boxY = Math.min(shotWin.dragStartY, cy);
                    shotWin.boxW = Math.abs(cx - shotWin.dragStartX);
                    shotWin.boxH = Math.abs(cy - shotWin.dragStartY);
                }
                onReleased: {
                    shotWin.draggingNew = false;
                    if (shotWin.selW < 12 || shotWin.selH < 12) {
                        shotWin.hasSelection = false;
                        shotWin.boxW = 0;
                        shotWin.boxH = 0;
                    }
                }
            }
        }

        // Interactive Selection Box (Move inside + 8 Resize Handles + Smart W x H Pill)
        Rectangle {
            id: selBox
            visible: shotWin.hasSelection && shotWin.selW >= 4 && shotWin.selH >= 4
            x: shotWin.selX
            y: shotWin.selY
            width: shotWin.selW
            height: shotWin.selH
            radius: 2
            color: "transparent"
            border.width: 2
            border.color: Theme.primary

            // Drag interior to reposition selected area without changing size
            MouseArea {
                id: moveMa
                anchors.fill: parent
                anchors.margins: 6
                enabled: shotWin.countdownLeft === 0
                preventStealing: true
                cursorShape: Qt.SizeAllCursor

                property real origX: 0
                property real origY: 0
                property real pressRootX: 0
                property real pressRootY: 0

                onPressed: (mouse) => {
                    const pt = moveMa.mapToItem(rootFocus, mouse.x, mouse.y);
                    origX = shotWin.boxX;
                    origY = shotWin.boxY;
                    pressRootX = pt.x;
                    pressRootY = pt.y;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed) return;
                    const pt = moveMa.mapToItem(rootFocus, mouse.x, mouse.y);
                    const maxX = Math.max(0, rootFocus.width - shotWin.boxW);
                    const maxY = Math.max(0, rootFocus.height - shotWin.boxH);
                    shotWin.boxX = Math.max(0, Math.min(maxX, origX + (pt.x - pressRootX)));
                    shotWin.boxY = Math.max(0, Math.min(maxY, origY + (pt.y - pressRootY)));
                }
            }

            // 8 Resize Handles (TL, T, TR, R, BR, B, BL, L)
            Repeater {
                model: [
                    { fx: 0.0, fy: 0.0, lm: true,  rm: false, tm: true,  bm: false, cur: Qt.SizeFDiagCursor, corner: true },
                    { fx: 0.5, fy: 0.0, lm: false, rm: false, tm: true,  bm: false, cur: Qt.SizeVerCursor,   corner: false },
                    { fx: 1.0, fy: 0.0, lm: false, rm: true,  tm: true,  bm: false, cur: Qt.SizeBDiagCursor, corner: true },
                    { fx: 1.0, fy: 0.5, lm: false, rm: true,  tm: false, bm: false, cur: Qt.SizeHorCursor,   corner: false },
                    { fx: 1.0, fy: 1.0, lm: false, rm: true,  tm: false, bm: true,  cur: Qt.SizeFDiagCursor, corner: true },
                    { fx: 0.5, fy: 1.0, lm: false, rm: false, tm: false, bm: true,  cur: Qt.SizeVerCursor,   corner: false },
                    { fx: 0.0, fy: 1.0, lm: true,  rm: false, tm: false, bm: true,  cur: Qt.SizeBDiagCursor, corner: true },
                    { fx: 0.0, fy: 0.5, lm: true,  rm: false, tm: false, bm: false, cur: Qt.SizeHorCursor,   corner: false }
                ]

                delegate: Item {
                    id: handleItem
                    required property var modelData

                    width: 24
                    height: 24
                    x: Math.round(selBox.width * modelData.fx - width / 2)
                    y: Math.round(selBox.height * modelData.fy - height / 2)
                    visible: modelData.corner || (selBox.width >= 44 && selBox.height >= 44)

                    Rectangle {
                        anchors.centerIn: parent
                        width: handleItem.modelData.corner ? 12 : 10
                        height: handleItem.modelData.corner ? 12 : 10
                        radius: handleItem.modelData.corner ? 6 : 5
                        color: handleMa.containsMouse || handleMa.pressed ? Theme.primary : "#FFFFFF"
                        border.width: 2
                        border.color: handleMa.containsMouse || handleMa.pressed ? "#FFFFFF" : Theme.primary
                    }

                    MouseArea {
                        id: handleMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: shotWin.countdownLeft === 0
                        preventStealing: true
                        cursorShape: handleItem.modelData.cur

                        property real origX: 0
                        property real origY: 0
                        property real origW: 0
                        property real origH: 0
                        property real pressRootX: 0
                        property real pressRootY: 0

                        onPressed: (mouse) => {
                            const pt = handleMa.mapToItem(rootFocus, mouse.x, mouse.y);
                            origX = shotWin.boxX;
                            origY = shotWin.boxY;
                            origW = shotWin.boxW;
                            origH = shotWin.boxH;
                            pressRootX = pt.x;
                            pressRootY = pt.y;
                        }

                        onPositionChanged: (mouse) => {
                            if (!pressed) return;
                            const pt = handleMa.mapToItem(rootFocus, mouse.x, mouse.y);
                            const dx = pt.x - pressRootX;
                            const dy = pt.y - pressRootY;
                            const minSz = 12;

                            if (handleItem.modelData.lm) {
                                const rightEdge = origX + origW;
                                const nextX = Math.max(0, Math.min(rightEdge - minSz, origX + dx));
                                shotWin.boxX = nextX;
                                shotWin.boxW = rightEdge - nextX;
                            } else if (handleItem.modelData.rm) {
                                shotWin.boxW = Math.max(minSz, Math.min(rootFocus.width - origX, origW + dx));
                            }

                            if (handleItem.modelData.tm) {
                                const bottomEdge = origY + origH;
                                const nextY = Math.max(0, Math.min(bottomEdge - minSz, origY + dy));
                                shotWin.boxY = nextY;
                                shotWin.boxH = bottomEdge - nextY;
                            } else if (handleItem.modelData.bm) {
                                shotWin.boxH = Math.max(minSz, Math.min(rootFocus.height - origY, origH + dy));
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: (shotWin.boxY + shotWin.boxH + 38 < rootFocus.height - 96)
                   ? (parent.height + 10)
                   : (shotWin.boxY >= 78 ? -34 : 10)
                width: dimTxt.implicitWidth + 18
                height: 24
                radius: Theme.radiusPill
                color: Theme.inverseSurface
                Text {
                    id: dimTxt
                    anchors.centerIn: parent
                    text: `${shotWin.selW} × ${shotWin.selH} px`
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: Theme.fgOnInverseSurface
                }
            }
        }

        // Countdown Pill when 3s Delayed Capture runs
        Rectangle {
            z: 20
            visible: shotWin.countdownLeft > 0
            anchors.centerIn: parent
            width: 118
            height: 118
            radius: 59
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.94)
            border.width: 2
            border.color: Theme.primary

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(shotWin.countdownLeft)
                    font.family: Theme.fontDisplay
                    font.pixelSize: 42
                    font.weight: Font.Bold
                    color: Theme.primary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Capturing..."
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    color: Theme.fgOnSurfaceVariant
                }
            }
        }

        // Top Instruction Cue (passive so dragging underneath at the top edge stays unobstructed)
        Rectangle {
            z: 15
            opacity: (shotWin.draggingNew || moveMa.pressed) ? 0.35 : 1.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            anchors.top: parent.top
            anchors.topMargin: 48
            anchors.horizontalCenter: parent.horizontalCenter
            width: hintRow.implicitWidth + 24
            height: 32
            radius: Theme.radiusPill
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.92)
            border.width: 1
            border.color: Theme.outlineVariant

            Row {
                id: hintRow
                anchors.centerIn: parent
                spacing: 8
                YohakuGlyph { icon: "photo_camera"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: shotWin.hasSelection
                          ? "Drag box to move or handles to resize — click 'Capture Area' or press Enter"
                          : "Drag anywhere (even edge-to-edge) to select an area (Esc to cancel)"
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    color: Theme.fgOnSurface
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Bottom macOS-Style Floating Screenshot Control Bar
        Rectangle {
            z: 20
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (Theme.dockPosition === "bottom" && !Theme.dockAutoHide) ? 82 : 30
            anchors.horizontalCenter: parent.horizontalCenter
            width: barRow.implicitWidth + 24
            height: 48
            radius: 18
            color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.95)
            border.width: 1
            border.color: Theme.outlineVariant

            MouseArea { anchors.fill: parent }

            Row {
                id: barRow
                anchors.centerIn: parent
                spacing: 8

                YohakuChip {
                    iconName: "crop"
                    text: shotWin.hasSelection ? "Capture Area" : "Drag Region"
                    active: shotWin.hasSelection
                    onClicked: {
                        if (shotWin.hasSelection && shotWin.selW >= 12 && shotWin.selH >= 12) {
                            shotWin.beginCapture("region");
                        }
                    }
                }

                YohakuChip {
                    iconName: "screenshot_monitor"
                    text: "Full Screen"
                    active: !shotWin.hasSelection
                    onClicked: shotWin.beginCapture("screen")
                }

                YohakuChip {
                    iconName: "timer"
                    text: "3s Timer"
                    onClicked: shotWin.beginCapture("delay")
                }

                Rectangle { width: 1; height: 22; color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }

                YohakuChip {
                    iconName: "content_copy"
                    text: "Clipboard"
                    active: Theme.screenshotCopyClipboard
                    onClicked: Theme.setSetting("shell.screenshotCopyClipboard", !Theme.screenshotCopyClipboard)
                }

                YohakuChip {
                    iconName: "folder_open"
                    text: "Folder"
                    onClicked: {
                        ShellState.screenshotOpen = false;
                        Quickshell.execDetached(["bash", "-c", "D=\"$1\"; case \"$D\" in '~') D=\"$HOME\";; '~/'*) D=\"$HOME/${D#\\~/}\";; esac; mkdir -p \"$D\" && exec xdg-open \"$D\"", "bash", Theme.screenshotDir || "~/Pictures/Screenshots"]);
                    }
                }

                YohakuChip {
                    iconName: "close"
                    text: "Cancel"
                    onClicked: {
                        delayCountdownTimer.stop();
                        ShellState.screenshotOpen = false;
                    }
                }
            }
        }
    }
}
