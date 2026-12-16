import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var pwr: (hub.settings && hub.settings.power) ? hub.settings.power : ({})

    Item { Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Sound (PipeWire / WirePlumber)"
        subtitle: "Adjust default sink output level and mute status."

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
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Displays & Fractional Scaling (wlr-randr)"
        subtitle: "Configure connected monitors and Night Light color temperature."

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            HubChip { text: "Detect Displays"; onClicked: hub.refreshDisplays() }
        }

        Repeater {
            model: hub.displays
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                radius: 12
                color: pal.surfaceLow || "#F1F4F2"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 14
                    Column {
                        Layout.fillWidth: true
                        Text { text: modelData.name || "Output"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B" }
                        Text { text: `Scale: ${modelData.scale || 1.0}x · ${modelData.transform || "normal"}`; font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
                    }
                    HubChip { text: "100%"; active: (modelData.scale || 1.0) === 1.0; onClicked: hub.applyDisplay(modelData.name, 1.0, modelData.transform || "normal") }
                    HubChip { text: "125%"; active: (modelData.scale || 1.0) === 1.25; onClicked: hub.applyDisplay(modelData.name, 1.25, modelData.transform || "normal") }
                    HubChip { text: "150%"; active: (modelData.scale || 1.0) === 1.5; onClicked: hub.applyDisplay(modelData.name, 1.5, modelData.transform || "normal") }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Night Light (Blue Light Filter)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: pwr.nightLightEnabled === true; onToggled: (c) => hub.setNightLight(c, pwr.nightLightTemp || 4200) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Warmth (${pwr.nightLightTemp || 4200} K)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 2400; to: 6500; stepSize: 100
                value: pwr.nightLightTemp !== undefined ? pwr.nightLightTemp : 4200
                onValueCommitted: (v) => hub.setNightLight(pwr.nightLightEnabled === true, Math.round(v))
            }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
