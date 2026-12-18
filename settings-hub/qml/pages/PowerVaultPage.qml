import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var pwr: (hub.settings && hub.settings.power) ? hub.settings.power : ({})
    readonly property var info: hub.systemInfo

    property var batInfo: ({ present: false, acOnline: false })
    property var sysSum: ({})

    Component.onCompleted: {
        batInfo = hub.getBatteryInfo();
        sysSum = hub.getSystemSummary();
    }
    onVisibleChanged: if (visible) {
        batInfo = hub.getBatteryInfo();
        sysSum = hub.getSystemSummary();
    }

    Item { Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Battery Health & Power Adapter"
        subtitle: batInfo.present
                  ? `${batInfo.deviceName || "BAT0"} · ${batInfo.status || "Ready"} · ${batInfo.acOnline ? "AC Plugged In" : "On Battery"}`
                  : "Live power supply status from /sys/class/power_supply"

        RowLayout {
            visible: batInfo.present === true
            Layout.fillWidth: true
            spacing: 16

            Column {
                spacing: 2
                Text { text: "Charge"; font.family: "Sora"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F" }
                Text { text: `${batInfo.capacity || 0}%`; font.family: "Red Hat Mono"; font.pixelSize: 18; font.weight: Font.Bold; color: pal.primary || "#00652C" }
            }
            Column {
                spacing: 2
                Text { text: "Battery Health"; font.family: "Sora"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F" }
                Text { text: (batInfo.healthPct > 0) ? `${batInfo.healthPct}%` : "Normal"; font.family: "Red Hat Mono"; font.pixelSize: 14; color: pal.onSurface || "#181C1B" }
            }
            Column {
                spacing: 2
                Text { text: "Cycle Count"; font.family: "Sora"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F" }
                Text { text: (batInfo.cycleCount > 0) ? String(batInfo.cycleCount) : "-"; font.family: "Red Hat Mono"; font.pixelSize: 14; color: pal.onSurface || "#181C1B" }
            }
            Column {
                visible: !!(batInfo.powerWatts)
                spacing: 2
                Text { text: "Draw"; font.family: "Sora"; font.pixelSize: 10; color: pal.onSurfaceVariant || "#3F493F" }
                Text { text: `${batInfo.powerWatts} W`; font.family: "Red Hat Mono"; font.pixelSize: 14; color: pal.onSurface || "#181C1B" }
            }
        }

        Text {
            visible: batInfo.present !== true
            text: "AC Workstation / Desktop Mode — no internal battery reported."
            font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F"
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

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { Layout.fillWidth: true; text: "Auto Suspend on Idle"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "15 min"; active: (pwr.autoSuspendSec || 0) === 900; onClicked: hub.setSetting("power.autoSuspendSec", 900) }
            HubChip { text: "30 min"; active: (pwr.autoSuspendSec || 0) === 1800; onClicked: hub.setSetting("power.autoSuspendSec", 1800) }
            HubChip { text: "Never"; active: (pwr.autoSuspendSec || 0) === 0; onClicked: hub.setSetting("power.autoSuspendSec", 0) }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            HubChip { text: "Sleep"; onClicked: hub.sessionAction("sleep") }
            HubChip { text: "Lock Screen"; onClicked: hub.sessionAction("lock") }
            HubChip { text: "Log Out"; onClicked: hub.sessionAction("logout") }
            HubChip { text: "Restart"; onClicked: hub.sessionAction("reboot") }
            HubChip { text: "Shut Down"; active: true; onClicked: hub.sessionAction("poweroff") }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Memory Optimization & Compressed ZRAM"
        subtitle: `RAM: ${sysSum.memUsedGb || "?"} / ${sysSum.memTotalGb || "?"} GB · GPU Profile: ${(sysSum.effectiveGraphicsProfile || "auto").toUpperCase()}`

        Text {
            Layout.fillWidth: true
            text: sysSum.hasZram
                  ? `Compressed ZRAM active (${sysSum.zramUsedMb || 0} / ${sysSum.zramTotalMb || 0} MB zstd) with Yohaku low-latency VM tuning.`
                  : "Yohaku VM tuning installed (/etc/sysctl.d/90-yohaku-memory.conf). Install systemd-zram-generator to enable ZRAM compression."
            font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F"
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            HubChip { text: "Refresh Stats"; onClicked: sysSum = hub.getSystemSummary() }
            HubChip { text: "Re-sync Compositor"; onClicked: hub.reloadCompositor() }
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
