import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var pwr: (hub.settings && hub.settings.power) ? hub.settings.power : ({})
    readonly property var sh: (hub.settings && hub.settings.shell) ? hub.settings.shell : ({})

    property var audioSinks: []
    property var audioStreams: []
    property var micInfo: ({ volume: 80, muted: false })

    function refreshAudioExtras() {
        audioSinks = hub.getAudioSinks();
        audioStreams = hub.getAudioStreams();
        micInfo = hub.getMicStatus();
    }

    Component.onCompleted: refreshAudioExtras()
    onVisibleChanged: if (visible) refreshAudioExtras()

    Item { Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Sound Output & Microphone (PipeWire)"
        subtitle: "Switch default output sink, adjust speaker level & control microphone input."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Master Output Volume (${hub.volumePercent}%)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: hub.audioMuted ? "Unmute" : "Mute"; active: hub.audioMuted; onClicked: hub.toggleAudioMute() }
        }

        HubSlider {
            Layout.fillWidth: true
            from: 0; to: 100; stepSize: 1
            value: hub.volumePercent
            onValueCommitted: (v) => hub.setVolumePercent(Math.round(v))
        }

        Text {
            visible: audioSinks.length > 0
            text: "Output Device"
            font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium
            color: pal.onSurface || "#181C1B"
        }

        Flow {
            visible: audioSinks.length > 0
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: audioSinks
                delegate: HubChip {
                    required property var modelData
                    text: modelData.description || modelData.id
                    active: modelData.active === true
                    onClicked: {
                        hub.setDefaultAudioSink(modelData.id);
                        audioSinks = hub.getAudioSinks();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: `Microphone Input (${micInfo.volume !== undefined ? micInfo.volume : 80}%)`
                font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B"
            }
            HubChip {
                text: micInfo.muted ? "Unmute Mic" : "Mute Mic"
                active: micInfo.muted === true
                onClicked: {
                    hub.setMicMute(!(micInfo.muted === true));
                    micInfo = hub.getMicStatus();
                }
            }
        }

        HubSlider {
            Layout.fillWidth: true
            from: 0; to: 120; stepSize: 2
            value: micInfo.volume !== undefined ? micInfo.volume : 80
            onValueCommitted: (v) => {
                hub.setMicVolume(Math.round(v));
                micInfo = hub.getMicStatus();
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Column {
                Layout.fillWidth: true
                Text { text: "System Sound Effects"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
                Text { text: "Chimes and subtle cues for login, screenshots, volume OSD & notifications"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubChip { text: "Test Chime"; onClicked: hub.playSystemSound("test") }
            HubChip { text: "Test Shutter"; onClicked: hub.playSystemSound("screenshot") }
            HubSwitch {
                checked: sh.soundFeedback !== false
                onToggled: (v) => hub.setSetting("shell.soundFeedback", v)
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Application Volume Mixer"
        subtitle: "Adjust per-app PipeWire playback volume and mute state independently"

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: audioStreams.length > 0 ? `${audioStreams.length} active audio stream(s)` : "No active app playback streams right now"
                font.family: "Sora"; font.pixelSize: 12; color: pal.onSurfaceVariant || "#3F493F"
            }
            HubChip { text: "Refresh Streams"; onClicked: audioStreams = hub.getAudioStreams() }
        }

        Repeater {
            model: audioStreams
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: streamCol.implicitHeight + 18
                radius: 10
                color: pal.surfaceLow || "#F1F4F2"

                ColumnLayout {
                    id: streamCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: modelData.mediaName && modelData.mediaName !== modelData.appName
                                  ? `${modelData.appName} — ${modelData.mediaName}`
                                  : (modelData.appName || "App Stream")
                            font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B"
                            elide: Text.ElideRight
                        }
                        Text {
                            text: `${modelData.volume || 100}%`
                            font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.primary || "#00652C"
                        }
                        HubChip {
                            text: modelData.muted ? "Unmute" : "Mute"
                            active: modelData.muted === true
                            onClicked: {
                                hub.setAudioStreamMute(modelData.index, !(modelData.muted === true));
                                audioStreams = hub.getAudioStreams();
                            }
                        }
                    }

                    HubSlider {
                        Layout.fillWidth: true
                        from: 0; to: 150; stepSize: 2
                        value: modelData.volume !== undefined ? modelData.volume : 100
                        onValueCommitted: (v) => {
                            hub.setAudioStreamVolume(modelData.index, Math.round(v));
                            audioStreams = hub.getAudioStreams();
                        }
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Displays, Resolution, Scale & Rotation"
        subtitle: "Configure connected monitors, refresh rate modes, fractional scale, brightness & Night Light."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Built-in Backlight (${hub.brightnessPercent}%)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 5; to: 100; stepSize: 1
                value: hub.brightnessPercent
                onValueCommitted: (v) => hub.setBrightnessPercent(Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            HubChip { text: "Detect Displays"; onClicked: hub.refreshDisplays() }
        }

        Repeater {
            model: hub.displays
            delegate: Rectangle {
                id: dispDel
                required property var modelData
                property string selectedMode: modelData.currentMode || ""
                Layout.fillWidth: true
                Layout.preferredHeight: dispCol.implicitHeight + 24
                radius: 12
                color: pal.surfaceLow || "#F1F4F2"

                ColumnLayout {
                    id: dispCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Column {
                            Layout.fillWidth: true
                            Text {
                                text: `${modelData.name || "Output"}${modelData.description ? " · " + modelData.description : ""}`
                                font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: pal.onSurface || "#181C1B"
                                elide: Text.ElideRight; width: parent.width
                            }
                            Text {
                                text: `${modelData.resolution || "Auto"}  ·  Pos (${modelData.posX || 0}, ${modelData.posY || 0})  ·  Scale ${modelData.scale || 1.0}x  ·  Rot ${modelData.transform || "normal"}`
                                font.family: "Red Hat Mono"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F"
                            }
                        }
                    }

                    Flow {
                        visible: (modelData.modeOptions || modelData.modeStrings || []).length > 0
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: (modelData.modeOptions && modelData.modeOptions.length > 0
                                        ? modelData.modeOptions
                                        : (modelData.modeStrings || []).map(function(m) { return { label: m, value: m }; })).slice(0, 6)
                            delegate: HubChip {
                                required property var modelData
                                text: modelData.label || modelData.value || ""
                                active: (dispDel.selectedMode || dispDel.modelData.currentMode || "") === (modelData.value || "")
                                onClicked: {
                                    const val = modelData.value || "";
                                    dispDel.selectedMode = val;
                                    hub.applyDisplayLayout(
                                        dispDel.modelData.name,
                                        val,
                                        dispDel.modelData.scale || 1.0,
                                        dispDel.modelData.transform || "normal",
                                        dispDel.modelData.posX || 0,
                                        dispDel.modelData.posY || 0,
                                        ""
                                    );
                                }
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        HubChip { text: "100%"; active: Math.abs((modelData.scale || 1.0) - 1.0) < 0.05; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", 1.0, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "125%"; active: Math.abs((modelData.scale || 1.0) - 1.25) < 0.05; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", 1.25, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "150%"; active: Math.abs((modelData.scale || 1.0) - 1.5) < 0.05; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", 1.5, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "175%"; active: Math.abs((modelData.scale || 1.0) - 1.75) < 0.05; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", 1.75, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "200%"; active: Math.abs((modelData.scale || 1.0) - 2.0) < 0.05; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", 2.0, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "0°"; active: (modelData.transform || "normal") === "normal"; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, "normal", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "90°"; active: (modelData.transform || "") === "90"; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, "90", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "180°"; active: (modelData.transform || "") === "180"; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, "180", modelData.posX || 0, modelData.posY || 0, "") }
                        HubChip { text: "270°"; active: (modelData.transform || "") === "270"; onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, "270", modelData.posX || 0, modelData.posY || 0, "") }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        HubChip {
                            text: "Origin (0,0)"
                            active: (modelData.posX || 0) === 0 && (modelData.posY || 0) === 0
                            onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, modelData.transform || "normal", 0, 0, "")
                        }
                        HubChip {
                            text: "Place Right"
                            onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, modelData.transform || "normal", modelData.curWidth || 1920, 0, "")
                        }
                        HubChip {
                            text: "Place Above"
                            onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, modelData.transform || "normal", 0, -(modelData.curHeight || 1080), "")
                        }
                        HubChip {
                            text: modelData.adaptiveSync ? "VRR: On" : "VRR: Off"
                            active: modelData.adaptiveSync === true
                            onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, modelData.adaptiveSync ? "disabled" : "enabled")
                        }
                        HubChip {
                            text: "Apply"
                            active: true
                            onClicked: hub.applyDisplayLayout(modelData.name, dispDel.selectedMode || modelData.currentMode || "", modelData.scale || 1.0, modelData.transform || "normal", modelData.posX || 0, modelData.posY || 0, "")
                        }
                    }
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
