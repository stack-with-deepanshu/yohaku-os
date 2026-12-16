import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "yohaku-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: Theme.surface

    property string cpuPct: "4%"
    property string memUsed: "2.1 GB"

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: sysPulseProc.running = true
    }

    Process {
        id: sysPulseProc
        command: ["sh", "-c", "awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf \"%.1f GB\", (t-a)/1048576}' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const txt = text.trim();
                if (txt.length > 0) root.memUsed = txt;
            }
        }
    }

    Image {
        anchors.fill: parent
        source: Theme.wallpaperPath.startsWith("/") ? ("file://" + Theme.wallpaperPath) : Theme.wallpaperPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: Theme.isDark ? 0.88 : 0.98
        Behavior on opacity { NumberAnimation { duration: Theme.animEnter } }
    }

    // Subtle atmospheric scrim (keeps wallpaper vivid for SceneFX glass blur & Launchpad)
    Rectangle {
        anchors.fill: parent
        color: Theme.isDark
            ? Theme.colorWithAlpha(Theme.surface, 0.16)
            : Theme.colorWithAlpha(Theme.surface, 0.05)
        Behavior on color { ColorAnimation { duration: Theme.animEnter } }
    }

    // Calm Canvas Orientation + Ambient System Pulse (matches YohakuOS HTML left zone)
    Column {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 84
        spacing: 22
        visible: (Theme.shellCfg.showGreeting !== false) && (MangoIpc.focusedClient.id === undefined || MangoIpc.focusedClient.id === null || MangoIpc.focusedClient.id === 0)

        Column {
            spacing: 8
            width: 340

            Text {
                text: {
                    const idx = Math.max(0, MangoIpc.activeTagIndex - 1);
                    const wsName = Theme.workspaceNames[idx] || ("Space " + MangoIpc.activeTagIndex);
                    return `WORKSPACE 0${MangoIpc.activeTagIndex} · ${wsName.toUpperCase()}`;
                }
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1.4
                color: Theme.primary
            }

            Text {
                text: {
                    const h = new Date().getHours();
                    const g = h < 12 ? "Good morning" : (h < 17 ? "Good afternoon" : "Good evening");
                    const u = Theme.shellCfg.userName || Quickshell.env("USER") || "Explorer";
                    return `${g}, ${u}`;
                }
                font.family: Theme.fontDisplay
                font.pixelSize: 38
                font.weight: Font.Bold
                color: Theme.fgOnSurface
                wrapMode: Text.WordWrap
                width: parent.width
            }

            Text {
                text: "Open space is intentional here—press Super + Space for the App Drawer or Super + Tab for Workspace Overview."
                font.family: Theme.fontUi
                font.pixelSize: 13
                color: Theme.fgOnSurfaceVariant
                wrapMode: Text.WordWrap
                lineHeight: 1.4
                width: parent.width
            }
        }

        // Ambient System Pulse Pill
        Rectangle {
            radius: Theme.radiusLg
            color: Theme.colorWithAlpha(Theme.surfaceLow, 0.88)
            border.width: 1
            border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.65)
            implicitWidth: pulseRow.implicitWidth + 32
            implicitHeight: 58

            Row {
                id: pulseRow
                anchors.centerIn: parent
                spacing: 16

                Column {
                    Text { text: "Memory"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnSurfaceVariant }
                    Text { text: root.memUsed; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.fgOnSurface }
                }

                Rectangle { width: 1; height: 26; color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }

                Column {
                    Text { text: "Windowing"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnSurfaceVariant }
                    Text { text: MangoIpc.isFloatingMode ? "Free Float" : "Hybrid Tile"; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.fgOnSurface }
                }

                Rectangle { width: 1; height: 26; color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }

                Column {
                    Text { text: "Theme"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnSurfaceVariant }
                    Text { text: Theme.themeShortLabel; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium; color: Theme.primary }
                }
            }
        }
    }
}
