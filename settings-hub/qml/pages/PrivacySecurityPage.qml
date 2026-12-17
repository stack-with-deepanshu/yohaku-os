import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var powerCfg: hub.settings.power || ({})
    readonly property var shellCfg: hub.settings.shell || ({})
    readonly property var winCfg: hub.settings.windowing || ({})

    Item { Layout.fillWidth: true; Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Lock Screen & User Identity"
        subtitle: "Configure automatic screen locking, wake security & sidebar profile name"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Column {
                Layout.fillWidth: true
                spacing: 4
                Text { text: "Display Name / Greeting User"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Rectangle {
                    width: parent.width; height: 36; radius: 10
                    color: pal.surfaceContainer || "#EBEFED"
                    border.width: userNameField.activeFocus ? 2 : 1
                    border.color: userNameField.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                    TextInput {
                        id: userNameField
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: "Sora"; font.pixelSize: 12
                        color: pal.onSurface || "#181C1B"
                        text: shellCfg.userName || ""
                        clip: true
                        onAccepted: hub.setSetting("shell.userName", text.trim())
                        Text {
                            visible: userNameField.text.length === 0
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            text: "Uses system username if blank"
                            font: userNameField.font
                            color: pal.onSurfaceVariant || "#3F493F"
                        }
                    }
                }
            }

            HubChip {
                Layout.alignment: Qt.AlignBottom
                text: "Save Name"
                active: true
                onClicked: hub.setSetting("shell.userName", userNameField.text.trim())
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show User Name on Lock Screen"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: powerCfg.showUserOnLockScreen !== false; onToggled: (v) => hub.setSetting("power.showUserOnLockScreen", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Require Password Immediately on Sleep / Wake"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: powerCfg.lockOnSuspend !== false; onToggled: (v) => hub.setSetting("power.lockOnSuspend", v) }
        }

        Text {
            text: "Auto-Lock Screen After Inactivity"
            font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium
            color: pal.onSurface || "#181C1B"
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { sec: 60, label: "1 min" },
                    { sec: 300, label: "5 min" },
                    { sec: 900, label: "15 min" },
                    { sec: 1800, label: "30 min" },
                    { sec: 0, label: "Never" }
                ]
                delegate: HubChip {
                    required property var modelData
                    readonly property int curLock: powerCfg.screenLockTimeoutSec !== undefined ? powerCfg.screenLockTimeoutSec : 300
                    text: modelData.label
                    active: curLock === modelData.sec
                    onClicked: hub.setSetting("power.screenLockTimeoutSec", modelData.sec)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            HubChip {
                text: "Lock Screen Now"
                onClicked: hub.sessionAction("lock")
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Clipboard, Paste & Capture Privacy"
        subtitle: "Manage stored clipboard history, X11/Wayland primary selection & screenshots"

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Block Middle-Click Primary Selection Paste"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text { text: "Prevents accidental pasting when pressing middle button"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch {
                checked: winCfg.disableMiddlePaste === true
                onToggled: (v) => hub.setSetting("windowing.disableMiddlePaste", v)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Include Pointer Cursor in Screenshots"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: shellCfg.screenshotIncludeCursor === true; onToggled: (v) => hub.setSetting("shell.screenshotIncludeCursor", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: "Clear stored Wayland clipboard & cliphist history"
                font.family: "Sora"; font.pixelSize: 12
                color: pal.onSurfaceVariant || "#3F493F"
            }
            HubChip {
                text: "Wipe Clipboard History"
                onClicked: hub.clearClipboardHistory()
            }
        }
    }

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
