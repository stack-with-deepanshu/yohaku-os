import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var pwr: (hub.settings && hub.settings.power) ? hub.settings.power : ({})
    readonly property var info: hub.systemInfo

    Item { Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "About This YohakuOS"
        subtitle: "Complete Debian/Ubuntu Desktop Environment (MangoWC + Quickshell + Global Token Sync)"

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Image {
                Layout.preferredWidth: 58
                Layout.preferredHeight: 58
                source: {
                    const tid = pal.id || "twilight";
                    if (tid === "sakura" || tid === "mineral") return "qrc:/brand/icon-mineral.png";
                    if (tid === "moss") return "qrc:/brand/icon-moss.png";
                    return "qrc:/brand/icon-scenic.png";
                }
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Column {
                Layout.fillWidth: true
                spacing: 3
                RowLayout {
                    spacing: 8
                    Image {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 16
                        source: "qrc:/brand/emblem.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Text {
                        text: "YohakuOS · 余白"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: pal.primary || "#C48BFF"
                    }
                }
                Text {
                    text: "Theme: " + (pal.label || "Twilight Dusk") + " · Icons: " + ((hub.settings && hub.settings.appearance && hub.settings.appearance.iconTheme) ? hub.settings.appearance.iconTheme : "Yohaku-Twilight")
                    font.family: "Sora"
                    font.pixelSize: 12
                    color: pal.onSurfaceVariant || "#3F493F"
                }
            }
        }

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
        title: "Power & Battery Management"
        subtitle: "Configure power-profiles-daemon and session lock timeouts."

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { Layout.fillWidth: true; text: "Power Profile"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Power Saver"; active: (pwr.powerProfile || "balanced") === "power-saver"; onClicked: hub.setPowerProfile("power-saver") }
            HubChip { text: "Balanced"; active: (pwr.powerProfile || "balanced") === "balanced"; onClicked: hub.setPowerProfile("balanced") }
            HubChip { text: "Performance"; active: (pwr.powerProfile || "balanced") === "performance"; onClicked: hub.setPowerProfile("performance") }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Auto Lock Screen (${Math.round((pwr.screenLockTimeoutSec || 300) / 60)} min)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 60; to: 1800; stepSize: 60
                value: pwr.screenLockTimeoutSec !== undefined ? pwr.screenLockTimeoutSec : 300
                onValueCommitted: (v) => hub.setSetting("power.screenLockTimeoutSec", Math.round(v))
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Time Vault (Btrfs / Timeshift Snapshots)"
        subtitle: "Create safe OS rollback checkpoints before major updates."

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            HubChip { text: "Refresh List"; onClicked: hub.refreshSnapshots() }
            HubChip { text: "Create Snapshot Now"; active: true; onClicked: hub.createSnapshot("Yohaku System Settings Checkpoint") }
        }

        Text {
            visible: hub.snapshots.length === 0
            text: "No snapshots listed yet (ensure Timeshift is configured on Btrfs/EXT4)."
            font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F"
        }

        Repeater {
            model: hub.snapshots
            delegate: Text {
                required property var modelData
                text: modelData.raw || ""
                font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.onSurface || "#181C1B"
            }
        }
    }

    Item { Layout.preferredHeight: 24 }
}
