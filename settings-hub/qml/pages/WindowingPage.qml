import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var win: (hub.settings && hub.settings.windowing) ? hub.settings.windowing : ({})

    Item { Layout.preferredHeight: 6 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Hybrid Floating + Tiling (Mango + Mutter)"
        subtitle: "Choose workspace mode and live MangoWC layout algorithm."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Active Workspace Mode"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Free Float (Mouse-First)"; active: (win.workspaceMode || "float") === "float"; onClicked: hub.setWorkspaceMode("float") }
            HubChip { text: "Hybrid Tile"; active: (win.workspaceMode || "float") !== "float"; onClicked: hub.setWorkspaceMode("hybrid") }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text { Layout.fillWidth: true; text: "Tiling Algorithm"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            Repeater {
                model: ["tile", "scroller", "dwindle", "grid", "monocle"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (win.tilingLayout || "tile") === modelData
                    onClicked: hub.setTilingLayout(modelData)
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Gaps, Snapping & Input"
        subtitle: "Mutter-style window edge snapping, touchpad gestures, and keyboard repeat."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Inner Gaps (${win.gapsInner || 8}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 0; to: 24; stepSize: 1; value: win.gapsInner !== undefined ? win.gapsInner : 8; onValueCommitted: (v) => hub.setSetting("windowing.gapsInner", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Outer Gaps (${win.gapsOuter || 14}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 0; to: 36; stepSize: 1; value: win.gapsOuter !== undefined ? win.gapsOuter : 14; onValueCommitted: (v) => hub.setSetting("windowing.gapsOuter", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Titlebar Fallback for Non-CSD Floating Apps"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
                Text { text: "Files, Terminal (Foot), Settings & Browsers draw controls inside cleanly"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch { checked: win.alwaysShowTitlebars !== false; onToggled: (c) => hub.setSetting("windowing.alwaysShowTitlebars", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Focus Follows Mouse (Off = Click to Focus)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: win.sloppyFocus === true; onToggled: (c) => hub.setSetting("windowing.sloppyFocus", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Mutter Edge & Window Snapping"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: win.floatingSnap !== false; onToggled: (c) => hub.setSetting("windowing.floatingSnap", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Top-Left Hot Corner Opens Overview"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: win.enableHotarea !== false; onToggled: (c) => hub.setSetting("windowing.enableHotarea", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Active Border Width (${win.borderWidth !== undefined ? win.borderWidth : 2}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 0; to: 6; stepSize: 1; value: win.borderWidth !== undefined ? win.borderWidth : 2; onValueCommitted: (v) => hub.setSetting("windowing.borderWidth", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Edge Snap Pull (${win.snapDistance !== undefined ? win.snapDistance : 32}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 8; to: 64; stepSize: 4; value: win.snapDistance !== undefined ? win.snapDistance : 32; onValueCommitted: (v) => hub.setSetting("windowing.snapDistance", Math.round(v)) }
        }
    }

    HubCard {
        id: workspacesCard
        Layout.leftMargin: 28; Layout.rightMargin: 28
        readonly property int wsCount: Math.max(1, Math.min(9, (hub.settings && hub.settings.shell && hub.settings.shell.workspaceCount !== undefined) ? hub.settings.shell.workspaceCount : 1))
        title: `Workspaces & Labels (${wsCount} Active)`
        subtitle: "Start minimal with 1 workspace or add up to 9 virtual spaces dynamically."

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { Layout.fillWidth: true; text: "Active Workspace Count"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip {
                text: "–"
                active: false
                onClicked: {
                    const n = Math.max(1, workspacesCard.wsCount - 1);
                    hub.setSetting("shell.workspaceCount", n);
                }
            }
            Text {
                text: String(workspacesCard.wsCount)
                font.family: "Red Hat Mono"; font.pixelSize: 14; font.weight: Font.Bold
                color: pal.primary || "#00652C"
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: 26
            }
            HubChip {
                text: "+"
                active: false
                onClicked: {
                    const n = Math.min(9, workspacesCard.wsCount + 1);
                    hub.setSetting("shell.workspaceCount", n);
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 12
            rowSpacing: 8

            Repeater {
                model: workspacesCard.wsCount
                delegate: RowLayout {
                    required property int index
                    readonly property var namesArr: win.workspaceNames || ["1 · Focus", "2 · Code", "3 · Web", "4 · Media", "5 · Notes", "6 · Misc"]
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: `S${index + 1}`
                        font.family: "Red Hat Mono"; font.pixelSize: 11; font.weight: Font.Bold
                        color: pal.primary || "#00652C"
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 8
                        color: pal.surfaceContainer || "#EBEFED"
                        border.width: wsField.activeFocus ? 2 : 1
                        border.color: wsField.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")
                        TextInput {
                            id: wsField
                            anchors.fill: parent
                            anchors.leftMargin: 10; anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: "Sora"; font.pixelSize: 12
                            color: pal.onSurface || "#181C1B"
                            text: namesArr[index] || `${index + 1}`
                            clip: true
                            onAccepted: {
                                const arr = namesArr.slice();
                                while (arr.length <= index) arr.push(String(arr.length + 1));
                                arr[index] = text.trim() || `${index + 1}`;
                                hub.setSetting("windowing.workspaceNames", arr);
                            }
                            onEditingFinished: {
                                const arr = namesArr.slice();
                                while (arr.length <= index) arr.push(String(arr.length + 1));
                                const v = text.trim() || `${index + 1}`;
                                if (arr[index] !== v) {
                                    arr[index] = v;
                                    hub.setSetting("windowing.workspaceNames", arr);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
