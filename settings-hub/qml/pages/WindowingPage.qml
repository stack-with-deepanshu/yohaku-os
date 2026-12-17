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
            Text { Layout.fillWidth: true; text: "Always Show Window Titlebars (Min / Max / Close)"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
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
            Text { Layout.fillWidth: true; text: "Natural Trackpad Scrolling"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: win.naturalScroll !== false; onToggled: (c) => hub.setSetting("windowing.naturalScroll", c) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Tap to Click"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: win.tapToClick !== false; onToggled: (c) => hub.setSetting("windowing.tapToClick", c) }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
