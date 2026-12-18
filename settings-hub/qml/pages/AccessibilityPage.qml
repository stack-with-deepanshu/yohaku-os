import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var app: (hub.settings && hub.settings.appearance) ? hub.settings.appearance : ({})
    readonly property var sh: (hub.settings && hub.settings.shell) ? hub.settings.shell : ({})

    property var a11yTools: ({ hasOsk: false, hasOrca: false, screenReaderEnabled: false })

    Component.onCompleted: a11yTools = hub.getAccessibilityTools()
    onVisibleChanged: if (visible) a11yTools = hub.getAccessibilityTools()

    Item { Layout.fillWidth: true; Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Vision, Contrast & Motion"
        subtitle: "Improve readability, sharpen borders across Shell/GTK/MangoWC, and reduce motion"

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "High Contrast Borders & Outlines"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text { text: "Strengthens panel edges, focus borders, and button outlines"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch {
                checked: app.highContrast === true
                onToggled: (v) => hub.setSetting("appearance.highContrast", v)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Reduce Motion"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text { text: "Disables zoom/slide transitions in Shell & MangoWC compositor"; font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F" }
            }
            HubSwitch {
                checked: app.animationsEnabled === false
                onToggled: (v) => hub.setSetting("appearance.animationsEnabled", !v)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Interface Text Size (${app.fontSize || 10}pt)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 9; to: 16; stepSize: 1
                value: app.fontSize !== undefined ? app.fontSize : 10
                onValueCommitted: (v) => hub.setSetting("appearance.fontSize", Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `Large Pointer Size (${app.cursorSize || 24}px)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 24; to: 48; stepSize: 4
                value: app.cursorSize !== undefined ? app.cursorSize : 24
                onValueCommitted: (v) => hub.setSetting("appearance.cursorSize", Math.round(v))
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Assistive Input & Spoken Feedback"
        subtitle: "Wayland On-Screen Keyboard (wvkbd / squeekboard) and Orca screen reader"

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "On-Screen Keyboard"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text {
                    text: a11yTools.hasOsk
                          ? "Tap 'Toggle Keyboard' or run `yohaku osk toggle`"
                          : "Install optional package `wvkbd` for virtual touch keyboard support"
                    font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F"
                }
            }
            HubChip {
                text: "Toggle Keyboard"
                active: a11yTools.hasOsk === true
                onClicked: hub.toggleScreenKeyboard()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Text { text: "Screen Reader (Orca)"; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
                Text {
                    text: a11yTools.hasOrca
                          ? "Reads focused UI elements aloud via AT-SPI2"
                          : "Install `gnome-orca` to enable spoken desktop feedback"
                    font.family: "Sora"; font.pixelSize: 11; color: pal.onSurfaceVariant || "#3F493F"
                }
            }
            HubSwitch {
                checked: a11yTools.screenReaderEnabled === true
                onToggled: (v) => {
                    hub.setScreenReaderEnabled(v);
                    a11yTools = hub.getAccessibilityTools();
                }
            }
        }
    }

    Item { Layout.fillWidth: true; Layout.preferredHeight: 24 }
}
