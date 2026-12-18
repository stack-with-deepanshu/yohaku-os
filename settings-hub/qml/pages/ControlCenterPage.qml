import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var winCfg: (hub.settings && hub.settings.windowing) ? hub.settings.windowing : ({})
    readonly property var pwrCfg: (hub.settings && hub.settings.power) ? hub.settings.power : ({})

    Item { Layout.preferredHeight: 4 }

    // 2x2 Quick Toggle Matrix (just like macOS Control Center inside System Settings)
    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Quick Control Center"
        subtitle: "Immediate system toggles, windowing mode, and live hardware sliders."

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            // Wi-Fi Tile
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                radius: 12
                color: hub.wifiEnabled ? (pal.surfaceVariant || "#DAE6D7") : (pal.surfaceLow || "#F1F4F2")
                border.width: 1
                border.color: hub.wifiEnabled ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Text {
                        text: hub.wifiEnabled ? "wifi" : "wifi_off"
                        font.family: "Material Symbols Outlined"; font.pixelSize: 20
                        color: hub.wifiEnabled ? (pal.primary || "#00652C") : (pal.onSurfaceVariant || "#3F493F")
                    }
                    Column {
                        Layout.fillWidth: true
                        Text { text: "Wi-Fi"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B" }
                        Text { text: hub.wifiEnabled ? "Enabled" : "Off"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: hub.setWifiEnabled(!hub.wifiEnabled)
                }
            }

            // Bluetooth Tile
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                radius: 12
                color: hub.bluetoothEnabled ? (pal.surfaceVariant || "#DAE6D7") : (pal.surfaceLow || "#F1F4F2")
                border.width: 1
                border.color: hub.bluetoothEnabled ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Text {
                        text: hub.bluetoothEnabled ? "bluetooth" : "bluetooth_disabled"
                        font.family: "Material Symbols Outlined"; font.pixelSize: 20
                        color: hub.bluetoothEnabled ? (pal.primary || "#00652C") : (pal.onSurfaceVariant || "#3F493F")
                    }
                    Column {
                        Layout.fillWidth: true
                        Text { text: "Bluetooth"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B" }
                        Text { text: hub.bluetoothEnabled ? "Active" : "Off"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: hub.setBluetoothPower(!hub.bluetoothEnabled)
                }
            }

            // Hybrid Tile / Free Float Tile
            Rectangle {
                id: modeTile
                readonly property bool floating: (winCfg.workspaceMode || "hybrid") === "float"
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                radius: 12
                color: pal.surfaceVariant || "#DAE6D7"
                border.width: 1
                border.color: pal.primary || "#00652C"
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Text {
                        text: modeTile.floating ? "filter_none" : "grid_view"
                        font.family: "Material Symbols Outlined"; font.pixelSize: 20
                        color: pal.primary || "#00652C"
                    }
                    Column {
                        Layout.fillWidth: true
                        Text { text: "Windowing Mode"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B" }
                        Text { text: modeTile.floating ? "Free Float" : "Hybrid Tile"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: hub.setWorkspaceMode(modeTile.floating ? "hybrid" : "float")
                }
            }

            // Theme / Night Light Quick Switch
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                radius: 12
                color: pal.surfaceLow || "#F1F4F2"
                border.width: 1
                border.color: pal.outlineVariant || "#BECABC"
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Text {
                        text: hub.isDark ? "dark_mode" : "light_mode"
                        font.family: "Material Symbols Outlined"; font.pixelSize: 20
                        color: pal.primary || "#00652C"
                    }
                    Column {
                        Layout.fillWidth: true
                        Text { text: "Appearance Mode"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B" }
                        Text { text: pal.label || (hub.isDark ? "Twilight Dusk" : "Sakura Dawn"); font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: hub.toggleTheme()
                }
            }
        }
    }

    // Live Audio, Brightness & Night Light Controls
    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Sound, Display & Night Light"

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Master Volume (${hub.volumePercent}%)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: hub.audioMuted ? "Unmute" : "Mute"; active: hub.audioMuted; onClicked: hub.toggleAudioMute() }
        }
        HubSlider {
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 1
            value: hub.volumePercent
            onValueCommitted: (v) => hub.setVolumePercent(Math.round(v))
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Display Brightness (${hub.brightnessPercent}%)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
        }
        HubSlider {
            Layout.fillWidth: true
            from: 5; to: 100; stepSize: 1
            value: hub.brightnessPercent
            onValueCommitted: (v) => hub.setBrightnessPercent(Math.round(v))
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Night Light Filter"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch {
                checked: pwrCfg.nightLightEnabled === true
                onToggled: (c) => hub.setNightLight(c, pwrCfg.nightLightTemp || 4200)
            }
        }
    }

    // Power & Quick Workspace Actions
    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Performance & Desktop Actions"

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { Layout.fillWidth: true; text: "Power Profile"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Saver"; active: (pwrCfg.powerProfile || "balanced") === "power-saver"; onClicked: hub.setPowerProfile("power-saver") }
            HubChip { text: "Balanced"; active: (pwrCfg.powerProfile || "balanced") === "balanced"; onClicked: hub.setPowerProfile("balanced") }
            HubChip { text: "Perf"; active: (pwrCfg.powerProfile || "balanced") === "performance"; onClicked: hub.setPowerProfile("performance") }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            HubChip { text: "Workspace Overview"; active: true; onClicked: hub.toggleOverview() }
            HubChip { text: "Open Foot Terminal"; active: false; onClicked: hub.launchTerminal() }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Focus & Built-In Screenshot Studio"
        subtitle: "Instant macOS-style capture tools and Notification Do Not Disturb"

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "Do Not Disturb (Silence Popups)"
                font.family: "Sora"; font.pixelSize: 13
                color: pal.onSurface || "#181C1B"
            }
            HubSwitch {
                checked: ((hub.settings && hub.settings.shell) ? hub.settings.shell : ({})).dndEnabled === true
                onToggled: (v) => hub.setSetting("shell.dndEnabled", v)
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            HubChip {
                text: "Screenshot Studio..."
                active: true
                onClicked: hub.launchScreenshot("")
            }
            HubChip {
                text: "Capture Full Screen"
                onClicked: hub.launchScreenshot("full")
            }
            HubChip {
                text: "3s Delayed Shot"
                onClicked: hub.launchScreenshot("delay")
            }
            HubChip {
                text: "Screenshots Folder"
                onClicked: hub.openScreenshotsFolder()
            }
            HubChip {
                text: "Lock Screen"
                onClicked: hub.sessionAction("lock")
            }
        }
    }

    Item { Layout.preferredHeight: 24 }
}
