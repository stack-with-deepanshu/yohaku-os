import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    spacing: 16
    readonly property var pal: hub.palette
    readonly property var app: (hub.settings && hub.settings.appearance) ? hub.settings.appearance : ({})
    readonly property string curThemeId: pal.id || app.themeMode || "twilight"
    readonly property string curWallpaper: app.wallpaperPath || "/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"
    property var installedFonts: ["Sora", "Ubuntu Sans"]
    property var installedIcons: ["Yohaku-Twilight", "Yohaku-Sakura", "Yohaku-Mineral", "Yohaku-Moss", "Papirus"]

    Component.onCompleted: {
        installedFonts = hub.listInstalledFonts();
        installedIcons = hub.listInstalledIconThemes();
    }

    Item { Layout.preferredHeight: 4 }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "System Theme & Accent"
        subtitle: "Updates Shell, MangoWC, GTK3/GTK4, Qt6, Terminal, and SDDM together."

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: [
                    { id: "twilight", name: "Twilight Dusk (Dark)", accent: "#C48BFF", bg: "#100C22" },
                    { id: "sakura", name: "Sakura Dawn (Light)", accent: "#B82E6F", bg: "#FAF7FD" },
                    { id: "mineral", name: "Daylight Mineral (Light)", accent: "#00652C", bg: "#F7FAF8" },
                    { id: "moss", name: "Deep Moss (Dark)", accent: "#79DB8D", bg: "#101413" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: curThemeId === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 12
                    color: selected ? (pal.surfaceVariant || "#43337A") : (pal.surfaceLow || "#171230")
                    border.width: selected ? 2 : 1
                    border.color: selected ? (pal.primary || modelData.accent) : (pal.outlineVariant || "#3F3168")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                            color: modelData.bg
                            border.width: 3
                            border.color: modelData.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            font.family: "Sora"
                            font.pixelSize: 12
                            font.weight: selected ? Font.DemiBold : Font.Normal
                            color: pal.onSurface || "#F3EEF9"
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.setThemeMode(modelData.id)
                    }
                }
            }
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
                model: ["", "#C48BFF", "#B82E6F", "#FF947A", "#00652C", "#79DB8D", "#0284C7"]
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
                                sourceSize.width: 320
                                sourceSize.height: 180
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

        Text { text: "UI & Headline Font"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: installedFonts
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (app.fontUi || "Sora") === modelData
                    onClicked: hub.setSetting("appearance.fontUi", modelData)
                }
            }
        }

        Text { text: "Icon Pack"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Medium; color: pal.onSurface || "#181C1B" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: installedIcons
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (app.iconTheme || "") === modelData
                    onClicked: hub.setSetting("appearance.iconTheme", modelData)
                }
            }
        }
    }

    HubCard {
        Layout.leftMargin: 28; Layout.rightMargin: 28
        title: "Pointer & Cursor"
        subtitle: "Live XCursor theme & pointer size synced across MangoWC, GTK & Qt"

        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: ["Yohaku-Cursor", "Adwaita", "Breeze", "DMZ-White"]
                delegate: HubChip {
                    required property string modelData
                    text: modelData
                    active: (app.cursorTheme || "Yohaku-Cursor") === modelData
                    onClicked: hub.setSetting("appearance.cursorTheme", modelData)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: `Cursor Pointer Size (${app.cursorSize !== undefined ? app.cursorSize : 24}px)`
                font.family: "Sora"; font.pixelSize: 13
                color: pal.onSurface || "#181C1B"
            }
            HubSlider {
                from: 16; to: 48; stepSize: 4
                value: app.cursorSize !== undefined ? app.cursorSize : 24
                onValueCommitted: (v) => hub.setSetting("appearance.cursorSize", Math.round(v))
            }
        }
    }

    Item { Layout.preferredHeight: 24 }
}
