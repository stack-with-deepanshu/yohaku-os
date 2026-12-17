import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var sh: (hub.settings && hub.settings.shell) ? hub.settings.shell : ({})
    readonly property string greetMode: sh.railGreetingMode || "auto"

    Item { Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Sidebar Greeting & Quotes"
        subtitle: "Centered vertically in the left Caelestia rail and updated dynamically with the time of day."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Greeting in Left Sidebar"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.showGreeting !== false; onToggled: (c) => hub.setSetting("shell.showGreeting", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: "Greeting Mode"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Auto (Time)"; active: greetMode === "auto"; onClicked: hub.setSetting("shell.railGreetingMode", "auto") }
            HubChip { text: "Custom Quote"; active: greetMode === "custom"; onClicked: hub.setSetting("shell.railGreetingMode", "custom") }
            HubChip { text: "Time + Quote"; active: greetMode === "both"; onClicked: hub.setSetting("shell.railGreetingMode", "both") }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10
                color: pal.surfaceLow || "#F1F4F2"
                border.width: quoteInput.activeFocus ? 2 : 1
                border.color: quoteInput.activeFocus ? (pal.primary || "#C48BFF") : (pal.outlineVariant || "#3F3168")

                TextInput {
                    id: quoteInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Sora"
                    font.pixelSize: 12
                    color: pal.onSurface || "#181C1B"
                    clip: true
                    text: sh.railGreetingCustom || ""
                    onAccepted: {
                        hub.setSetting("shell.railGreetingCustom", text.trim());
                        if (greetMode === "auto" && text.trim().length > 0) {
                            hub.setSetting("shell.railGreetingMode", "both");
                        }
                    }

                    Text {
                        visible: quoteInput.text.length === 0
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Type any custom greeting, quote, or status (e.g. Stay calm & ship)..."
                        font: quoteInput.font
                        color: pal.onSurfaceVariant || "#3F493F"
                        opacity: 0.72
                    }
                }
            }

            HubChip {
                text: "Apply"
                active: true
                onClicked: {
                    const cleaned = quoteInput.text.trim();
                    hub.setSetting("shell.railGreetingCustom", cleaned);
                    if (cleaned.length > 0 && greetMode === "auto") {
                        hub.setSetting("shell.railGreetingMode", "both");
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { text: "Quick Quotes:"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            Repeater {
                model: ["Yohaku · 余白", "Deep Focus", "Craft cleanly", "Breathe & Build"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    onClicked: {
                        quoteInput.text = modelData;
                        hub.setSetting("shell.railGreetingCustom", modelData);
                        if (greetMode === "auto") {
                            hub.setSetting("shell.railGreetingMode", "both");
                        }
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Top Status Bar & Cutefish Global Menu"
        subtitle: "Configure Global Menu, Dynamic Island, and Workspace Capsules."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Top Bar Global Menu (File / Edit / View)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.topBarGlobalMenu !== false; onToggled: (c) => hub.setSetting("shell.topBarGlobalMenu", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Center Dynamic Island (Media & Pulse)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.topBarDynamicIsland !== false; onToggled: (c) => hub.setSetting("shell.topBarDynamicIsland", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Workspace Pills in Left Sidebar"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.topBarWorkspaces !== false; onToggled: (c) => hub.setSetting("shell.topBarWorkspaces", c) }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Concept Dock, Desktop Folders & Widgets"
        subtitle: "Switch between an infused bottom bezel notch or left sidebar dock, and manage movable desktop widgets & folders."

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: "Dock Placement"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Bottom Notch"; active: (sh.dockPosition || "bottom") !== "left"; onClicked: hub.setSetting("shell.dockPosition", "bottom") }
            HubChip { text: "Left Sidebar"; active: (sh.dockPosition || "bottom") === "left"; onClicked: hub.setSetting("shell.dockPosition", "left") }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Dock Icon Size (${sh.dockIconSize || 34}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 28; to: 52; stepSize: 2; value: sh.dockIconSize !== undefined ? sh.dockIconSize : 34; onValueCommitted: (v) => hub.setSetting("shell.dockIconSize", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Auto-Hide Bottom Dock Notch"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.dockAutoHide === true; onToggled: (c) => hub.setSetting("shell.dockAutoHide", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Folders & Files on Desktop (~/Desktop)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.showDesktopIcons !== false; onToggled: (c) => hub.setSetting("shell.showDesktopIcons", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Movable System Monitor on Desktop"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip {
                text: "Reset Pos"
                onClicked: {
                    hub.setSetting("shell.sysmonX", -1);
                    hub.setSetting("shell.sysmonY", -1);
                }
            }
            HubSwitch { checked: sh.showSystemMonitor !== false; onToggled: (c) => hub.setSetting("shell.showSystemMonitor", c) }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
