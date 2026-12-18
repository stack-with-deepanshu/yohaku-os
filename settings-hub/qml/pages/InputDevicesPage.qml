import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var winCfg: hub.settings.windowing || ({})
    property string newMods: "SUPER"

    Item { Layout.fillWidth: true; Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Keyboard & Input Method"
        subtitle: "Synced live to MangoWC XKB layout, repeat curve & NumLock state"

        Text {
            text: "Keyboard Layout"
            font.family: "Sora"
            font.pixelSize: 12
            font.weight: Font.Medium
            color: pal.onSurface || "#181C1B"
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { code: "us", label: "US English" },
                    { code: "gb", label: "UK English" },
                    { code: "in", label: "India (Eng)" },
                    { code: "de", label: "Deutsch" },
                    { code: "fr", label: "Français" },
                    { code: "es", label: "Español" },
                    { code: "jp", label: "Japanese" }
                ]
                delegate: HubChip {
                    required property var modelData
                    text: modelData.label
                    active: (winCfg.keyboardLayout || "us") === modelData.code
                    onClicked: hub.setSetting("windowing.keyboardLayout", modelData.code)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Key Repeat Speed"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: `${winCfg.repeatRate !== undefined ? winCfg.repeatRate : 30} chars/s`
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: 10; to: 80; stepSize: 2
                value: winCfg.repeatRate !== undefined ? winCfg.repeatRate : 30
                onValueCommitted: (val) => hub.setSetting("windowing.repeatRate", Math.round(val))
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Delay Until Repeat"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: `${winCfg.repeatDelay !== undefined ? winCfg.repeatDelay : 400} ms`
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: 150; to: 800; stepSize: 25
                value: winCfg.repeatDelay !== undefined ? winCfg.repeatDelay : 400
                onValueCommitted: (val) => hub.setSetting("windowing.repeatDelay", Math.round(val))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Enable NumLock Automatically at Login"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch {
                checked: winCfg.numlockOn !== false
                onToggled: (v) => hub.setSetting("windowing.numlockOn", v)
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Trackpad"
        subtitle: "Mutter-style multi-touch tap, scroll direction & palm rejection"

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Tap to Click"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.tapToClick !== false; onToggled: (v) => hub.setSetting("windowing.tapToClick", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Tap and Drag Windows / Text"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.tapAndDrag !== false; onToggled: (v) => hub.setSetting("windowing.tapAndDrag", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Natural Scrolling (Content Follows Fingers)"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.trackpadNaturalScroll !== false; onToggled: (v) => hub.setSetting("windowing.trackpadNaturalScroll", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Disable Trackpad While Typing"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.trackpadDisableWhileTyping !== false; onToggled: (v) => hub.setSetting("windowing.trackpadDisableWhileTyping", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Left-Handed Primary Button Swap"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.trackpadLeftHanded === true; onToggled: (v) => hub.setSetting("windowing.trackpadLeftHanded", v) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Tracking Speed"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: Number(winCfg.trackpadSpeed !== undefined ? winCfg.trackpadSpeed : 0.0).toFixed(2)
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: -0.8; to: 0.8; stepSize: 0.05
                value: winCfg.trackpadSpeed !== undefined ? winCfg.trackpadSpeed : 0.0
                onValueCommitted: (val) => hub.setSetting("windowing.trackpadSpeed", Math.round(val * 100) / 100)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Two-Finger Scroll Factor"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: `${Number(winCfg.trackpadScrollFactor !== undefined ? winCfg.trackpadScrollFactor : 1.0).toFixed(1)}x`
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: 0.4; to: 2.0; stepSize: 0.1
                value: winCfg.trackpadScrollFactor !== undefined ? winCfg.trackpadScrollFactor : 1.0
                onValueCommitted: (val) => hub.setSetting("windowing.trackpadScrollFactor", Math.round(val * 10) / 10)
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "External Mouse"
        subtitle: "Independent pointer acceleration, wheel speed & scroll direction"

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Mouse Natural Scrolling"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.mouseNaturalScroll === true; onToggled: (v) => hub.setSetting("windowing.mouseNaturalScroll", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Left-Handed Button Swap"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.mouseLeftHanded === true; onToggled: (v) => hub.setSetting("windowing.mouseLeftHanded", v) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Disable Middle-Click Primary Paste"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: winCfg.disableMiddlePaste === true; onToggled: (v) => hub.setSetting("windowing.disableMiddlePaste", v) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Pointer Acceleration Speed"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: Number(winCfg.mouseSpeed !== undefined ? winCfg.mouseSpeed : 0.0).toFixed(2)
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: -0.8; to: 0.8; stepSize: 0.05
                value: winCfg.mouseSpeed !== undefined ? winCfg.mouseSpeed : 0.0
                onValueCommitted: (val) => hub.setSetting("windowing.mouseSpeed", Math.round(val * 100) / 100)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "Wheel Scroll Multiplier"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurface || "#181C1B" }
                Text {
                    text: `${Number(winCfg.mouseScrollFactor !== undefined ? winCfg.mouseScrollFactor : 1.0).toFixed(1)}x`
                    font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                }
            }
            HubSlider {
                Layout.fillWidth: true
                from: 0.4; to: 2.5; stepSize: 0.1
                value: winCfg.mouseScrollFactor !== undefined ? winCfg.mouseScrollFactor : 1.0
                onValueCommitted: (val) => hub.setSetting("windowing.mouseScrollFactor", Math.round(val * 10) / 10)
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "YohakuOS Keyboard Shortcuts"
        subtitle: "Built-in compositor, launcher, screenshot and windowing shortcuts"

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 14
            rowSpacing: 8

            Repeater {
                model: [
                    { keys: "Super + Space", desc: "Open App Launcher" },
                    { keys: "Print / Super+Shift+S", desc: "Screenshot Studio Overlay" },
                    { keys: "Super + Shift + 3 / 4", desc: "Instant Full / Area Capture" },
                    { keys: "Super + W", desc: "Toggle Float / Hybrid Tile" },
                    { keys: "Super + Tab", desc: "Workspace Overview" },
                    { keys: "Super + L", desc: "Lock Session Screen" },
                    { keys: "Super + ,", desc: "Open System Settings" },
                    { keys: "Alt + Drag Left / Right", desc: "Move / Resize Any Window" }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        implicitWidth: keyTxt.implicitWidth + 14
                        implicitHeight: 24
                        radius: 7
                        color: pal.surfaceHigh || "#E6EAE8"
                        border.width: 1
                        border.color: pal.outlineVariant || "#BECABC"
                        Text {
                            id: keyTxt
                            anchors.centerIn: parent
                            text: modelData.keys
                            font.family: "Red Hat Mono"
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: pal.primary || "#00652C"
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.desc
                        font.family: "Sora"
                        font.pixelSize: 11
                        color: pal.onSurface || "#181C1B"
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Custom Keyboard Shortcuts"
        subtitle: "Add custom command bindings synced directly into MangoWC (~/.config/mango/yohaku-theme.conf)"

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { text: "Modifiers:"; font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F" }
            Repeater {
                model: ["SUPER", "SUPER+SHIFT", "SUPER+ALT", "CTRL+ALT"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: root.newMods === modelData
                    onClicked: root.newMods = modelData
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                Layout.preferredWidth: 110; Layout.preferredHeight: 36; radius: 10
                color: pal.surfaceContainer || "#EBEFED"
                border.width: scKeyField.activeFocus ? 2 : 1
                border.color: scKeyField.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                TextInput {
                    id: scKeyField
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Red Hat Mono"; font.pixelSize: 12
                    color: pal.onSurface || "#181C1B"; clip: true
                    Text { visible: scKeyField.text.length === 0; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Key (e.g. b)"; font: scKeyField.font; color: pal.onSurfaceVariant || "#3F493F"; opacity: 0.7 }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 36; radius: 10
                color: pal.surfaceContainer || "#EBEFED"
                border.width: scCmdField.activeFocus ? 2 : 1
                border.color: scCmdField.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                TextInput {
                    id: scCmdField
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Red Hat Mono"; font.pixelSize: 12
                    color: pal.onSurface || "#181C1B"; clip: true
                    Text { visible: scCmdField.text.length === 0; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "App/cmd (e.g. firefox) or dispatcher"; font: scCmdField.font; color: pal.onSurfaceVariant || "#3F493F"; opacity: 0.7 }
                }
            }
            HubChip {
                text: "Add Bind"
                active: true
                onClicked: {
                    if (hub.addCustomShortcut(root.newMods, scKeyField.text, scCmdField.text, scCmdField.text)) {
                        scKeyField.text = "";
                        scCmdField.text = "";
                    }
                }
            }
        }

        Repeater {
            model: winCfg.customShortcuts || []
            delegate: Rectangle {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10
                color: pal.surfaceLow || "#F1F4F2"
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                    Text {
                        text: `${modelData.mods}+${modelData.key}`
                        font.family: "Red Hat Mono"; font.pixelSize: 11; font.weight: Font.Bold
                        color: pal.primary || "#00652C"
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.action || modelData.label || ""
                        font.family: "Sora"; font.pixelSize: 12
                        color: pal.onSurface || "#181C1B"; elide: Text.ElideRight
                    }
                    HubChip { text: "Remove"; onClicked: hub.removeCustomShortcut(index) }
                }
            }
        }
    }

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
