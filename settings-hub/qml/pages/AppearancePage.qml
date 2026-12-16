import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var app: (hub.settings && hub.settings.appearance) ? hub.settings.appearance : ({})
    readonly property string curWallpaper: app.wallpaperPath || "/usr/share/backgrounds/yohaku/mineral-sculptural.svg"

    Item { Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "System Theme & Accent"
        subtitle: "Updates Shell, MangoWC, GTK3/GTK4, Qt6, Terminal, and SDDM together."

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            HubChip { text: "Daylight Mineral (Light)"; active: !hub.isDark; onClicked: hub.setThemeMode("mineral") }
            HubChip { text: "Deep Moss (Dark)"; active: hub.isDark; onClicked: hub.setThemeMode("moss") }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "Extract Matugen Palette from Wallpaper"
                font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B"
            }
            HubSwitch {
                checked: app.useWallpaperPalette === true
                onToggled: (c) => hub.setSetting("appearance.useWallpaperPalette", c)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "Accent"
                font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B"
                Layout.fillWidth: true
            }
            Repeater {
                model: ["", "#00652C", "#15803D", "#CA8A04", "#0284C7", "#97344A"]
                delegate: Rectangle {
                    required property string modelData
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                    color: modelData === "" ? (pal.primary || "#00652C") : modelData
                    border.width: (app.accentColor || "") === modelData ? 3 : 1
                    border.color: pal.onSurface || "#181C1B"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.setSetting("appearance.accentColor", modelData)
                    }
                }
            }
        }
    }

    // Live Wallpaper Picker Gallery + Custom Image Picker
    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Wallpaper & Backdrop"
        subtitle: "Select a YohakuOS backdrop or choose any custom PNG/JPG/SVG wallpaper."

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: curWallpaper.split("/").pop() || "Default"
                font.family: "Red Hat Mono"
                font.pixelSize: 11
                color: pal.onSurfaceVariant || "#3F493F"
                elide: Text.ElideMiddle
            }
            HubChip { text: "Refresh"; onClicked: hub.refreshWallpapers() }
            HubChip { text: "Choose Image..."; active: true; onClicked: hub.pickAndApplyWallpaper() }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: hub.wallpapers
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: curWallpaper === modelData.path

                    Layout.fillWidth: true
                    Layout.preferredHeight: 118
                    radius: 12
                    color: pal.surfaceLow || "#F1F4F2"
                    border.width: selected ? 2 : 1
                    border.color: selected ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: pal.background || "#101413"
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: modelData.url
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: "Sora"
                                font.pixelSize: 11
                                font.weight: selected ? Font.DemiBold : Font.Normal
                                color: selected ? (pal.primary || "#00652C") : (pal.onSurface || "#181C1B")
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: selected
                                text: "check_circle"
                                font.family: "Material Symbols Outlined"
                                font.pixelSize: 15
                                color: pal.primary || "#00652C"
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.applyWallpaper(modelData.path)
                    }
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Fonts & Icon Pack"
        subtitle: "System-wide typography and icon theme synchronized to GTK, Qt, and Shell."

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: `UI Font Size (${app.fontSize || 10}pt)`; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubSlider {
                from: 8; to: 14; stepSize: 1
                value: app.fontSize !== undefined ? app.fontSize : 10
                onValueCommitted: (v) => hub.setSetting("appearance.fontSize", Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "UI & Headline Fonts"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Sora + Ubuntu Sans"; active: (app.fontUi || "Sora") === "Sora"; onClicked: hub.setSetting("appearance.fontUi", "Sora") }
            HubChip { text: "Ubuntu Sans Only"; active: (app.fontUi || "Sora") === "Ubuntu Sans"; onClicked: hub.setSetting("appearance.fontUi", "Ubuntu Sans") }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Icon Pack"; font.family: "Sora"; font.pixelSize: 13; color: pal.onSurface || "#181C1B" }
            HubChip { text: "Yohaku-Mineral"; active: (app.iconTheme || "") === "Yohaku-Mineral"; onClicked: hub.setSetting("appearance.iconTheme", "Yohaku-Mineral") }
            HubChip { text: "Yohaku-Moss"; active: (app.iconTheme || "") === "Yohaku-Moss"; onClicked: hub.setSetting("appearance.iconTheme", "Yohaku-Moss") }
            HubChip { text: "Papirus"; active: (app.iconTheme || "") === "Papirus"; onClicked: hub.setSetting("appearance.iconTheme", "Papirus") }
        }
    }

    Item { Layout.preferredHeight: 24 }
}
