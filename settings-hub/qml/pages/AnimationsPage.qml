import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var app: (hub.settings && hub.settings.appearance) ? hub.settings.appearance : ({})
    readonly property real curScale: app.animationScale !== undefined ? Number(app.animationScale) : 1.0
    property var sysSum: ({})

    Component.onCompleted: sysSum = hub.getSystemSummary()
    onVisibleChanged: if (visible) sysSum = hub.getSystemSummary()

    Item { Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Graphics & Intel UHD Smoothness Profile"
        subtitle: `Detected: ${sysSum.gpuVendor || "Wayland GPU"} · Effective: ${(sysSum.effectiveGraphicsProfile || "auto").toUpperCase()}`

        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { id: "auto", label: "Auto (Hardware-Aware)" },
                    { id: "igpu", label: "Intel UHD Smooth" },
                    { id: "balanced", label: "Balanced" },
                    { id: "ultra", label: "Ultra Glass" },
                    { id: "low-mem", label: "Low-Memory Saver" }
                ]
                delegate: HubChip {
                    required property var modelData
                    text: modelData.label
                    active: (app.graphicsProfile || "auto") === modelData.id
                    onClicked: {
                        hub.setSetting("appearance.graphicsProfile", modelData.id);
                        sysSum = hub.getSystemSummary();
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Window & Shell Animations"
        subtitle: "Control MangoWC compositor transitions and Quickshell Launchpad / Dock motion."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Enable Smooth Desktop Animations"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch {
                checked: app.animationsEnabled !== false
                onToggled: (c) => hub.setSetting("appearance.animationsEnabled", c)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: "Window Open Animation"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            Repeater {
                model: ["zoom", "slide", "fade", "none"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (app.animationTypeOpen || "zoom") === modelData
                    onClicked: hub.setSetting("appearance.animationTypeOpen", modelData)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: "Window Close Animation"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            Repeater {
                model: ["zoom", "slide", "fade", "none"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (app.animationTypeClose || "zoom") === modelData
                    onClicked: hub.setSetting("appearance.animationTypeClose", modelData)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: `Animation Speed (${curScale.toFixed(1)}x)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Snappy (0.6x)"; active: Math.abs(curScale - 0.6) < 0.08; onClicked: hub.setSetting("appearance.animationScale", 0.6) }
            HubChip { text: "Balanced (1.0x)"; active: Math.abs(curScale - 1.0) < 0.08; onClicked: hub.setSetting("appearance.animationScale", 1.0) }
            HubChip { text: "Fluid (1.5x)"; active: Math.abs(curScale - 1.5) < 0.08; onClicked: hub.setSetting("appearance.animationScale", 1.5) }
        }

        HubSlider {
            Layout.fillWidth: true
            from: 0.4; to: 2.0; stepSize: 0.1
            value: curScale
            onValueCommitted: (v) => hub.setSetting("appearance.animationScale", Math.round(v * 10) / 10)
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "SceneFX Frosted Glass Blur & Corners"
        subtitle: "Tune real-time backdrop blur behind Launchpad, Dock, Control Center, and windows."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "SceneFX Frosted Background Blur"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: app.blurEnabled !== false; onToggled: (c) => hub.setSetting("appearance.blurEnabled", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Blur Radius (${app.blurRadius || 8})`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 1; to: 14; stepSize: 1
                value: app.blurRadius !== undefined ? app.blurRadius : 8
                onValueCommitted: (v) => hub.setSetting("appearance.blurRadius", Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Window Corner Radius (${app.windowRadius || 16}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 0; to: 24; stepSize: 1
                value: app.windowRadius !== undefined ? app.windowRadius : 16
                onValueCommitted: (v) => hub.setSetting("appearance.windowRadius", Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Soft Elevation Shadows"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: app.shadowsEnabled !== false; onToggled: (c) => hub.setSetting("appearance.shadowsEnabled", c) }
        }
    }

    Item { Layout.preferredHeight: 24 }
}
