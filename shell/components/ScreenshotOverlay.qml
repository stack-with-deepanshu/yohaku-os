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
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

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

    property bool hasSelection: false
    property bool dragging: false
    property real startX: 0
    property real startY: 0
    property real curX: 0
    property real curY: 0
    property string pendingMode: "full"
    property string pendingRegion: ""
    property int countdownLeft: 0

    readonly property int selX: Math.round(Math.min(startX, curX))
    readonly property int selY: Math.round(Math.min(startY, curY))
    readonly property int selW: Math.round(Math.abs(curX - startX))
    readonly property int selH: Math.round(Math.abs(curY - startY))

    onVisibleChanged: {
        if (visible) {
            hasSelection = false;
            dragging = false;
            countdownLeft = 0;
            rootFocus.forceActiveFocus();
        }
    }

    function beginCapture(mode: string): void {
        if (mode === "region" && hasSelection && selW >= 12 && selH >= 12) {
            const ox = Math.round((shotWin.modelData.x || 0) + Theme.leftRailWidth + selX);
            const oy = Math.round((shotWin.modelData.y || 0) + 36 + selY);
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

        // Curved dimmer with spotlight cut-out effect around dragged selection
        Rectangle {
            id: backdrop
            anchors.fill: parent
            topLeftRadius: 18
            topRightRadius: 18
            bottomRightRadius: 18
            bottomLeftRadius: 28
            color: shotWin.hasSelection
                   ? Qt.rgba(0.03, 0.02, 0.07, 0.16)
                   : Qt.rgba(0.03, 0.02, 0.07, 0.34)
            border.width: 1
            border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.45)

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                onPressed: (mouse) => {
                    if (shotWin.countdownLeft > 0) return;
                    shotWin.dragging = true;
                    shotWin.hasSelection = true;
                    shotWin.startX = mouse.x;
                    shotWin.startY = mouse.y;
                    shotWin.curX = mouse.x;
                    shotWin.curY = mouse.y;
                }
                onPositionChanged: (mouse) => {
                    if (!shotWin.dragging) return;
                    shotWin.curX = Math.max(0, Math.min(backdrop.width, mouse.x));
                    shotWin.curY = Math.max(0, Math.min(backdrop.height, mouse.y));
                }
                onReleased: {
                    shotWin.dragging = false;
                    if (shotWin.selW < 12 || shotWin.selH < 12) {
                        shotWin.hasSelection = false;
                    }
                }
            }
        }

        // Live Selection Marquee Box + W x H Dimension Pill
        Rectangle {
            visible: shotWin.hasSelection && shotWin.selW >= 4 && shotWin.selH >= 4
            x: shotWin.selX
            y: shotWin.selY
            width: shotWin.selW
            height: shotWin.selH
            radius: 10
            color: Theme.colorWithAlpha(Theme.primary, 0.10)
            border.width: 2
            border.color: Theme.primary

            Rectangle {
                anchors.top: parent.bottom
                anchors.topMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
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

        // Top Instruction Cue
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 16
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
                          ? "Region selected — click 'Capture Area' or press Enter"
                          : "Drag anywhere to select an area, or choose a capture mode below (Esc to cancel)"
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    color: Theme.fgOnSurface
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Bottom macOS-Style Floating Screenshot Control Bar
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (Theme.dockPosition === "bottom" && !Theme.dockAutoHide) ? 74 : 24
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
