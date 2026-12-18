import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var shellCfg: hub.settings.shell || ({})

    Item { Layout.fillWidth: true; Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Focus & Do Not Disturb"
        subtitle: "Silence banner popups while still collecting history in Notification Center"

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Do Not Disturb"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text { text: "Suppress floating toast popups on desktop"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch {
                checked: shellCfg.dndEnabled === true
                onToggled: (v) => hub.setSetting("shell.dndEnabled", v)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Show Previews on Lock Screen"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text { text: "Display summary badges when session is locked"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch {
                checked: shellCfg.notifOnLockScreen !== false
                onToggled: (v) => hub.setSetting("shell.notifOnLockScreen", v)
            }
        }

        Text {
            text: "Toast Banner Auto-Hide Duration"
            font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium
            color: pal.onSurface || "#181C1B"
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { sec: 3, label: "3 sec" },
                    { sec: 6, label: "6 sec (Default)" },
                    { sec: 10, label: "10 sec" },
                    { sec: 0, label: "Keep Open" }
                ]
                delegate: HubChip {
                    required property var modelData
                    readonly property int curSec: shellCfg.notifTimeoutSec !== undefined ? shellCfg.notifTimeoutSec : 6
                    text: modelData.label
                    active: curSec === modelData.sec
                    onClicked: hub.setSetting("shell.notifTimeoutSec", modelData.sec)
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Menu Bar & Clock Display"
        subtitle: "Choose which telemetry, date, clock & Global Menu items appear in TopBar"

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Use 24-Hour Clock (Rail & Lock Screen)"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.clock24h !== false; onToggled: (v) => hub.setSetting("shell.clock24h", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Date in Top Bar"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.showDateInBar !== false; onToggled: (v) => hub.setSetting("shell.showDateInBar", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Battery Percentage"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.showBatteryPercent !== false; onToggled: (v) => hub.setSetting("shell.showBatteryPercent", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show CPU & RAM Pill in Top Bar"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.showTelemetryInBar !== false; onToggled: (v) => hub.setSetting("shell.showTelemetryInBar", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Cutefish App Global Menu Bar"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.topBarGlobalMenu !== false; onToggled: (v) => hub.setSetting("shell.topBarGlobalMenu", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "System Sound Feedback (Alerts, Volume, Capture)"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.soundFeedback !== false; onToggled: (v) => hub.setSetting("shell.soundFeedback", v) }
        }
    }

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
