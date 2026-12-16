import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    property int guideTab: 1
    readonly property var pal: hub.palette
    readonly property var info: hub.systemInfo

    Item { Layout.fillWidth: true; Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "YohakuOS System Status"
        subtitle: "Unified Desktop Environment (MangoWC + Quickshell + Global Token Sync)"

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 20

            Text { text: "Desktop"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Text { text: info.desktop || "YohakuOS 1.0 (Wayland)"; font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }

            Text { text: "Base OS"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Text { text: info.os || "Ubuntu / Debian"; font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }

            Text { text: "Compositor"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Text { text: info.compositor || "Yohaku-Mango (wlroots + scenefx)"; font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }

            Text { text: "Shell"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Text { text: info.shell || "Yohaku Shell (Quickshell v0.3.2)"; font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }

            Text { text: "Kernel"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Text { text: `${info.kernel || ""} (${info.arch || ""})`; font.family: "Red Hat Mono"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Your 60-Second Tour"
        subtitle: "Everything is unified here — no split system vs shell panels."

        Row {
            spacing: 8
            HubChip { text: "1. Navigate"; active: guideTab === 1; onClicked: guideTab = 1 }
            HubChip { text: "2. Themes"; active: guideTab === 2; onClicked: guideTab = 2 }
            HubChip { text: "3. Hybrid Tile"; active: guideTab === 3; onClicked: guideTab = 3 }
        }

        Text {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.family: "Sora"
            font.pixelSize: 13
            color: pal.onSurface || "#181C1B"
            text: guideTab === 1
                  ? "Click Apps on the bottom dock—or press Super + Space—to search and launch any installed app. Top-bar Global Menu dynamically displays File / Edit / View for active apps."
                  : (guideTab === 2
                     ? "Switch between Daylight Mineral and Deep Moss once: YohakuOS refreshes MangoWC, Quickshell, GTK3/4, Qt6 sliders, Foot terminal, and SDDM together."
                     : "Switch any workspace cleanly between Hybrid Tile (tile/scroller/dwindle) and Free Float with Super + W or the top-bar chip, or press Super + Tab for Mutter-style Workspace Overview.")
        }

        Row {
            spacing: 10
            HubChip { text: "Open Terminal"; active: true; onClicked: hub.launchTerminal() }
            HubChip { text: "Workspace Overview"; active: false; onClicked: hub.toggleOverview() }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
