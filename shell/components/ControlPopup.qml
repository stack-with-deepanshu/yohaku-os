import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../services"
import "widgets"

PanelWindow {
    id: ctrl

    required property var modelData
    screen: modelData
    visible: ShellState.controlCenterOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-control-popup"
    WlrLayershell.keyboardFocus: ShellState.controlCenterOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        right: true
    }
    margins {
        top: 44
        right: 16
    }

    implicitWidth: 360
    implicitHeight: panelCol.implicitHeight + 36
    color: "transparent"

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    property real brightnessPct: ShellState.brightnessLevel

    function refreshBrightness(): void {
        if (!brightQueryProc.running)
            brightQueryProc.running = true;
    }

    onVisibleChanged: {
        if (visible)
            refreshBrightness();
    }

    Component.onCompleted: refreshBrightness()

    Process {
        id: brightQueryProc
        command: [
            "sh", "-c",
            "if command -v brightnessctl >/dev/null 2>&1; then "
            + "pct=$(brightnessctl -m 2>/dev/null | awk -F, '{gsub(\"%\",\"\",$4); if ($4!=\"\") {printf \"%.4f\", $4/100; exit}}'); "
            + "if [ -n \"$pct\" ]; then printf '%s\\n' \"$pct\"; exit 0; fi; fi; "
            + "for d in /sys/class/backlight/*; do "
            + "[ -r \"$d/brightness\" ] && [ -r \"$d/max_brightness\" ] && "
            + "awk -v c=\"$(cat \"$d/brightness\")\" -v m=\"$(cat \"$d/max_brightness\")\" "
            + "'BEGIN{if(m>0) printf \"%.4f\\n\", c/m}' && exit 0; done"
        ]
        stdout: SplitParser {
            onRead: (data) => {
                const v = parseFloat(data.trim());
                if (!isNaN(v) && v >= 0 && v <= 1) {
                    ShellState.brightnessLevel = Math.max(0.05, v);
                }
            }
        }
    }

    Item {
        width: 1
        height: 1
        opacity: 0
        focus: ShellState.controlCenterOpen
        Keys.onEscapePressed: ShellState.closeAllPopups()
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusXl
        color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.88)
        border.width: 1
        border.color: Theme.outlineVariant

        ColumnLayout {
            id: panelCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 16

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Column {
                    Layout.fillWidth: true
                    Text {
                        text: "Quick Control"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        color: Theme.fgOnSurface
                    }
                    Text {
                        text: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
                              ? `Battery ${Math.round(UPower.displayDevice.percentage * 100)}%`
                              : "AC Power · YohakuOS"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.fgOnSurfaceVariant
                    }
                }

                YohakuChip {
                    iconName: "monitoring"
                    text: "Monitor"
                    onClicked: {
                        ShellState.controlCenterOpen = false;
                        ShellState.toggleMonitor();
                    }
                }

                YohakuChip {
                    iconName: "settings"
                    text: "Settings"
                    active: true
                    onClicked: {
                        ShellState.controlCenterOpen = false;
                        Theme.openSettingsHub();
                    }
                }
            }

            // 2x2 Quick Toggle Tiles
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 10

                // Wi-Fi Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: Networking.wifiEnabled ? Theme.colorWithAlpha(Theme.primary, 0.14) : Theme.surfaceLow
                    border.width: 1
                    border.color: Networking.wifiEnabled ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
                            size: 20
                            color: Networking.wifiEnabled ? Theme.primary : Theme.fgOnSurfaceVariant
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Wi-Fi"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: Networking.wifiEnabled ? "Connected" : "Off"
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                }

                // Bluetooth Tile
                Rectangle {
                    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: btOn ? Theme.colorWithAlpha(Theme.primary, 0.14) : Theme.surfaceLow
                    border.width: 1
                    border.color: btOn ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: btOn ? "bluetooth" : "bluetooth_disabled"
                            size: 20
                            color: btOn ? Theme.primary : Theme.fgOnSurfaceVariant
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Bluetooth"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: btOn ? "Active" : "Off"
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Bluetooth.defaultAdapter) {
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                            }
                        }
                    }
                }

                // Hybrid Tile / Free Float Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: !MangoIpc.isFloatingMode ? Theme.colorWithAlpha(Theme.primary, 0.14) : Theme.surfaceLow
                    border.width: 1
                    border.color: !MangoIpc.isFloatingMode ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: MangoIpc.isFloatingMode ? "filter_none" : "grid_view"
                            size: 20
                            color: Theme.primary
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Windowing"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: MangoIpc.isFloatingMode ? "Free Float" : "Hybrid Tile"
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MangoIpc.toggleWorkspaceMode()
                    }
                }

                // Daylight Mineral / Deep Moss Theme Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: Theme.colorWithAlpha(Theme.secondary, 0.12)
                    border.width: 1
                    border.color: Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: Theme.isDark ? "light_mode" : "dark_mode"
                            size: 20
                            color: Theme.secondary
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Theme"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: Theme.themeShortLabel
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.toggleTheme()
                    }
                }

                // Do Not Disturb / Focus Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: Theme.dndEnabled ? Theme.colorWithAlpha(Theme.primary, 0.14) : Theme.surfaceLow
                    border.width: 1
                    border.color: Theme.dndEnabled ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: Theme.dndEnabled ? "notifications_off" : "notifications_active"
                            size: 20
                            color: Theme.dndEnabled ? Theme.primary : Theme.fgOnSurfaceVariant
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Focus"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: Theme.dndEnabled ? "DND Active" : "Alerts On"
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Theme.setSetting("shell.dndEnabled", !Theme.dndEnabled)
                    }
                }

                // Built-in Screenshot Studio Tile
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Theme.radiusMd
                    color: shotTileMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceLow
                    border.width: 1
                    border.color: Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        YohakuGlyph {
                            icon: "photo_camera"
                            size: 20
                            color: Theme.secondary
                        }
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: "Screenshot"
                                font.family: Theme.fontUi
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.fgOnSurface
                            }
                            Text {
                                text: "Area / Full / 3s"
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    MouseArea {
                        id: shotTileMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellState.controlCenterOpen = false;
                            ShellState.toggleScreenshot(ctrl.modelData.name || "");
                        }
                    }
                }
            }

            // Audio Output Slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    YohakuGlyph { icon: "volume_up"; size: 18; color: Theme.primary }
                    Text {
                        Layout.fillWidth: true
                        text: Pipewire.defaultAudioSink ? (Pipewire.defaultAudioSink.description || "Audio Output") : "Audio Output"
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        color: Theme.fgOnSurface
                        elide: Text.ElideRight
                    }
                    Text {
                        text: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio)
                              ? `${Math.round(Pipewire.defaultAudioSink.audio.volume * 100)}%` : "0%"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.fgOnSurfaceVariant
                    }
                }
                YohakuSlider {
                    Layout.fillWidth: true
                    enabled: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.audio !== null
                    value: (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio)
                           ? Pipewire.defaultAudioSink.audio.volume : 0.5
                    onMoved: (val) => {
                        if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
                            Pipewire.defaultAudioSink.audio.volume = val;
                            ShellState.showOsd("volume_up", "Volume", val, true);
                        }
                    }
                }
            }

            // Display Brightness Slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    YohakuGlyph { icon: "brightness_6"; size: 18; color: Theme.secondary }
                    Text {
                        Layout.fillWidth: true
                        text: "Display Brightness"
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        color: Theme.fgOnSurface
                    }
                    Text {
                        text: `${Math.round(ctrl.brightnessPct * 100)}%`
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.fgOnSurfaceVariant
                    }
                }
                YohakuSlider {
                    Layout.fillWidth: true
                    accentColor: Theme.secondary
                    value: ctrl.brightnessPct
                    onMoved: (val) => {
                        ShellState.brightnessLevel = val;
                        const pct = Math.max(5, Math.round(val * 100));
                        Quickshell.execDetached(["brightnessctl", "set", `${pct}%`]);
                        ShellState.showOsd("brightness_6", "Brightness", val, true);
                    }
                }
            }

            // Power Profiles Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "Power"
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    color: Theme.fgOnSurfaceVariant
                    Layout.fillWidth: true
                }
                YohakuChip {
                    text: "Saver"
                    active: PowerProfiles.profile === PowerProfile.PowerSaver
                    onClicked: PowerProfiles.profile = PowerProfile.PowerSaver
                }
                YohakuChip {
                    text: "Balanced"
                    active: PowerProfiles.profile === PowerProfile.Balanced
                    onClicked: PowerProfiles.profile = PowerProfile.Balanced
                }
                YohakuChip {
                    text: "Perf"
                    active: PowerProfiles.profile === PowerProfile.Performance
                    onClicked: PowerProfiles.profile = PowerProfile.Performance
                }
            }
        }
    }
}
