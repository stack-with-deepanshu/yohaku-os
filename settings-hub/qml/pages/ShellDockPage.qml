import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var sh: (hub.settings && hub.settings.shell) ? hub.settings.shell : ({})

    Item { Layout.preferredHeight: 6 }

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
            Text { Layout.fillWidth: true; text: "Workspace Pills in Top Bar"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.topBarWorkspaces !== false; onToggled: (c) => hub.setSetting("shell.topBarWorkspaces", c) }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Futuristic 3-Zone Levitating Dock"
        subtitle: "Adjust dock icon dimensions and desktop greeting overlay."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Dock Icon Size (${sh.dockIconSize || 34}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider { from: 28; to: 52; stepSize: 2; value: sh.dockIconSize !== undefined ? sh.dockIconSize : 34; onValueCommitted: (v) => hub.setSetting("shell.dockIconSize", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Show Calm Canvas Greeting when Desktop Empty"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSwitch { checked: sh.showGreeting !== false; onToggled: (c) => hub.setSetting("shell.showGreeting", c) }
        }
    }

    Item { Layout.preferredHeight: 28 }
}
