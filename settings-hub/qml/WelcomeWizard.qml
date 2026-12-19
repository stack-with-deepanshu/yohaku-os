import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"

// First-Boot Welcome & Onboarding Wizard (`yohaku-welcome` / `yohaku-hub --welcome`).
// Shares YohakuOS TokenSync design tokens and integrated circular window controls cleanly.
ApplicationWindow {
    id: wiz

    visible: true
    width: 780
    height: 560
    minimumWidth: 680
    minimumHeight: 500
    title: "Welcome to YohakuOS"
    color: "transparent"

    readonly property var pal: hub.palette
    readonly property var cfg: hub.settings
    readonly property var info: hub.systemInfo
    readonly property var appCfg: (cfg && cfg.appearance) ? cfg.appearance : ({})
    readonly property var winCfg: (cfg && cfg.windowing) ? cfg.windowing : ({})
    readonly property var shCfg: (cfg && cfg.shell) ? cfg.shell : ({})

    property int step: 0
    readonly property int totalSteps: 5
    readonly property var stepTitles: ["Welcome", "Atmosphere", "Ergonomics", "Shortcuts", "Ready"]

    onClosing: hub.markWelcomed()

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: wiz.pal.background || "#100C22"
        border.width: 1
        border.color: wiz.pal.outlineVariant || "#3F3168"
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Unified Headerbar with Window Drag & Circular Yohaku Controls
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: wiz.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: wiz.pal.outlineVariant || "#3F3168"
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: wiz.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 16
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 16
                        source: "qrc:/brand/emblem.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        text: "YohakuOS Setup · 余白"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: wiz.pal.onSurface || "#F3EEF9"
                    }

                    Item { Layout.fillWidth: true }

                    // Step Breadcrumb Dots
                    Row {
                        spacing: 6
                        Repeater {
                            model: wiz.totalSteps
                            delegate: Rectangle {
                                required property int index
                                readonly property bool active: index === wiz.step
                                readonly property bool passed: index < wiz.step
                                width: active ? 22 : 8
                                height: 8
                                radius: 4
                                color: active ? (wiz.pal.primary || "#C48BFF")
                                              : (passed ? (wiz.pal.primaryContainer || "#642AB5") : (wiz.pal.surfaceHighest || "#362B66"))
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wiz.step = index
                                }
                            }
                        }
                    }

                    Item { Layout.preferredWidth: 10 }

                    // Minimize & Close circular Yohaku buttons
                    Row {
                        spacing: 7
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: minMa.containsMouse ? "#FBBF24" : "#F59E0B"
                            Text { anchors.centerIn: parent; text: "–"; font.family: "Sora"; font.pixelSize: 11; font.weight: Font.Bold; color: "#FFFFFF" }
                            MouseArea { id: minMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wiz.showMinimized() }
                        }
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: clsMa.containsMouse ? "#FB7185" : "#F43F5E"
                            Text { anchors.centerIn: parent; text: "×"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Bold; color: "#FFFFFF" }
                            MouseArea {
                                id: clsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hub.markWelcomed();
                                    wiz.close();
                                }
                            }
                        }
                    }
                }
            }

            // Main Step Viewport
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // STEP 0: WELCOME
                ColumnLayout {
                    visible: wiz.step === 0
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 18

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 20

                        Image {
                            Layout.preferredWidth: 88
                            Layout.preferredHeight: 88
                            source: {
                                const tid = wiz.pal.id || "twilight";
                                if (tid === "sakura" || tid === "mineral") return "qrc:/brand/icon-mineral.png";
                                if (tid === "moss") return "qrc:/brand/icon-moss.png";
                                return "qrc:/brand/icon-scenic.png";
                            }
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: "Welcome to YohakuOS 1.5"
                                font.family: "Ubuntu Sans"
                                font.pixelSize: 26
                                font.weight: Font.Bold
                                color: wiz.pal.onSurface || "#F3EEF9"
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Intentional negative space meets a Wayland-native desktop combining MangoWC + SceneFX compositing, Quickshell Caelestia chrome, Cutefish Global Menu, and live Global Token Sync."
                                font.family: "Sora"
                                font.pixelSize: 13
                                color: wiz.pal.onSurfaceVariant || "#C9BBE3"
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 12

                        Repeater {
                            model: [
                                { title: "One Token Contract", desc: "Switch theme once — MangoWC, Shell, GTK3/4, Qt6, Foot, Fish, and Fastfetch update atomically." },
                                { title: "Float + Hybrid Tiling", desc: "Start in familiar Free Float or switch per-workspace to Tile, Dwindle, Scroller, Grid, or Monocle." },
                                { title: "Wayland Global Menu", desc: "Active File / Edit / View menus and Dynamic Island media pill right inside the Morphing Top Bar." },
                                { title: "Fastfetch & Quick Look", desc: "Pixel-crisp Sixel/Chafa Fastfetch branding (`yohaku fetch`) and instant Spacebar file previews." }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: hiCol.implicitHeight + 22
                                radius: 14
                                color: wiz.pal.surfaceLow || "#171230"
                                border.width: 1
                                border.color: wiz.pal.outlineVariant || "#3F3168"
                                Column {
                                    id: hiCol
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.margins: 12
                                    spacing: 4
                                    Text { text: modelData.title; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: wiz.pal.primary || "#C48BFF" }
                                    Text { width: parent.width; text: modelData.desc; font.family: "Sora"; font.pixelSize: 11; color: wiz.pal.onSurfaceVariant || "#C9BBE3"; wrapMode: Text.WordWrap }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 1: VISUAL ATMOSPHERE
                ColumnLayout {
                    visible: wiz.step === 1
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    Text {
                        text: "Choose Your Visual Atmosphere"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 22
                        font.weight: Font.Bold
                        color: wiz.pal.onSurface || "#F3EEF9"
                    }
                    Text {
                        text: "Pick a calibrated palette — your wallpaper, icons, compositor borders, terminal, and Fastfetch logo sync immediately."
                        font.family: "Sora"
                        font.pixelSize: 12
                        color: wiz.pal.onSurfaceVariant || "#C9BBE3"
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 14

                        Repeater {
                            model: [
                                { id: "twilight", name: "Twilight Dusk", tag: "Dark · Amethyst & Sunset", bg: "#100C22", fg: "#F3EEF9", pri: "#C48BFF", sec: "#FF947A" },
                                { id: "sakura", name: "Sakura Dawn", tag: "Light · Blossom & Alpine", bg: "#FAF7FD", fg: "#1E163B", pri: "#B82E6F", sec: "#5E3FA3" },
                                { id: "mineral", name: "Daylight Mineral", tag: "Light · Clean Jade Crisp", bg: "#F7FAF8", fg: "#181C1B", pri: "#00652C", sec: "#168049" },
                                { id: "moss", name: "Deep Moss", tag: "Dark · Forest & Emerald", bg: "#101413", fg: "#E1E3DF", pri: "#79DB8D", sec: "#4ADE80" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: (wiz.pal.id || "twilight") === modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 16
                                color: wiz.pal.surfaceLow || "#171230"
                                border.width: selected ? 2 : 1
                                border.color: selected ? (wiz.pal.primary || "#C48BFF") : (wiz.pal.outlineVariant || "#3F3168")

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 10
                                        color: modelData.bg
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.14)

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 10
                                            Rectangle { width: 26; height: 26; radius: 13; color: modelData.pri }
                                            Rectangle { width: 26; height: 26; radius: 13; color: modelData.sec }
                                            Rectangle { width: 26; height: 26; radius: 13; color: modelData.fg }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Column {
                                            Layout.fillWidth: true
                                            Text { text: modelData.name; font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold; color: wiz.pal.onSurface || "#F3EEF9" }
                                            Text { text: modelData.tag; font.family: "Sora"; font.pixelSize: 11; color: wiz.pal.onSurfaceVariant || "#C9BBE3" }
                                        }
                                        HubChip {
                                            text: selected ? "Active" : "Select"
                                            active: selected
                                            onClicked: hub.setThemeMode(modelData.id)
                                        }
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
                }

                // STEP 2: WORKSPACE, DOCK & SOUND
                ColumnLayout {
                    visible: wiz.step === 2
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    Text {
                        text: "Workspace, Dock & Sound Ergonomics"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 22
                        font.weight: Font.Bold
                        color: wiz.pal.onSurface || "#F3EEF9"
                    }

                    HubCard {
                        title: "Window Management Mode"
                        subtitle: "Switch per-workspace anytime with Super + W"
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            HubChip {
                                text: "Free Float (Mouse-First)"
                                active: (wiz.winCfg.workspaceMode || "float") === "float"
                                onClicked: hub.setWorkspaceMode("float")
                            }
                            HubChip {
                                text: "Hybrid Tile (Auto Layouts)"
                                active: (wiz.winCfg.workspaceMode || "float") === "hybrid"
                                onClicked: hub.setWorkspaceMode("hybrid")
                            }
                        }
                    }

                    HubCard {
                        title: "Infused Dock Placement"
                        subtitle: "Anchor the 3-zone Caelestia dock in the bottom notch or inside the left rail"
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            HubChip {
                                text: "Bottom Infused Notch"
                                active: (wiz.shCfg.dockPosition || "bottom") === "bottom"
                                onClicked: hub.setSetting("shell.dockPosition", "bottom")
                            }
                            HubChip {
                                text: "Left Integrated Rail"
                                active: (wiz.shCfg.dockPosition || "bottom") === "left"
                                onClicked: hub.setSetting("shell.dockPosition", "left")
                            }
                        }
                    }

                    HubCard {
                        title: "System Sound Effects"
                        subtitle: "Subtle acoustic feedback for login chimes, volume steps, screenshots, and notifications"
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: (wiz.shCfg.soundFeedback !== false) ? "System sounds enabled" : "System sounds muted"
                                font.family: "Sora"; font.pixelSize: 12; color: wiz.pal.onSurface || "#F3EEF9"
                            }
                            HubChip {
                                text: "Test Chime"
                                onClicked: hub.playSystemSound("test")
                            }
                            HubSwitch {
                                checked: wiz.shCfg.soundFeedback !== false
                                onToggled: (v) => hub.setSetting("shell.soundFeedback", v)
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 3: ESSENTIAL SHORTCUTS
                ColumnLayout {
                    visible: wiz.step === 3
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    Text {
                        text: "Essential Shortcuts & Gestures"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 22
                        font.weight: Font.Bold
                        color: wiz.pal.onSurface || "#F3EEF9"
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 10

                        Repeater {
                            model: [
                                { keys: "Super + Space", action: "Smart Launchpad (Apps, =Math, >Cmd, @Windows, /Files)" },
                                { keys: "Super + Tab", action: "Workspace Overview with drag-and-drop tiles" },
                                { keys: "Super + Shift + S", action: "Edge-to-edge Screenshot Studio" },
                                { keys: "Super + Enter", action: "Open Foot Terminal (run `fastfetch` or `yfetch`)" },
                                { keys: "Super + W", action: "Flip workspace between Free Float & Hybrid Tile" },
                                { keys: "Spacebar (Files/Desktop)", action: "Instant Quick Look File Preview" },
                                { keys: "Super + T", action: "Cycle system theme palette live" },
                                { keys: "3-Finger Swipe", action: "Switch workspaces or open Overview cleanly" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: scCol.implicitHeight + 18
                                radius: 12
                                color: wiz.pal.surfaceLow || "#171230"
                                border.width: 1
                                border.color: wiz.pal.outlineVariant || "#3F3168"
                                Column {
                                    id: scCol
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.margins: 10
                                    spacing: 3
                                    Text { text: modelData.keys; font.family: "Red Hat Mono"; font.pixelSize: 12; font.weight: Font.Bold; color: wiz.pal.primary || "#C48BFF" }
                                    Text { width: parent.width; text: modelData.action; font.family: "Sora"; font.pixelSize: 11; color: wiz.pal.onSurfaceVariant || "#C9BBE3"; wrapMode: Text.WordWrap }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // STEP 4: ALL SET
                ColumnLayout {
                    visible: wiz.step === 4
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 16

                    Item { Layout.fillHeight: true }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 68
                            radius: 34
                            color: wiz.pal.primaryContainer || "#642AB5"
                            Text {
                                anchors.centerIn: parent
                                text: "✓"
                                font.family: "Sora"; font.pixelSize: 30; font.weight: Font.Bold
                                color: wiz.pal.onPrimaryContainer || "#FFFFFF"
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "YohakuOS is Ready!"
                            font.family: "Ubuntu Sans"; font.pixelSize: 24; font.weight: Font.Bold
                            color: wiz.pal.onSurface || "#F3EEF9"
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.maximumWidth: 520
                            horizontalAlignment: Text.AlignHCenter
                            text: "You can re-launch this tour anytime from App Drawer or System Settings -> General & About."
                            font.family: "Sora"; font.pixelSize: 12
                            color: wiz.pal.onSurfaceVariant || "#C9BBE3"
                            wrapMode: Text.WordWrap
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12

                        HubChip {
                            text: "Open Terminal (Fastfetch)"
                            onClicked: {
                                hub.markWelcomed();
                                hub.launchTerminalFastfetch();
                                wiz.close();
                            }
                        }
                        HubChip {
                            text: "Open System Settings"
                            onClicked: {
                                hub.markWelcomed();
                                hub.sessionAction("open-settings");
                                wiz.close();
                            }
                        }
                    }

                    // Option A (Zero Redistribution): Official Zed installer fetched directly from zed.dev on click
                    HubCard {
                        Layout.maximumWidth: 580
                        Layout.alignment: Qt.AlignHCenter
                        title: "Optional Developer Tool — Zed Editor"
                        subtitle: "Not bundled in the ISO; downloaded directly from https://zed.dev/install.sh under Zed Terms of Service."

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: hub.isZedInstalled() ? "Zed is already installed on this computer." : "Install official Zed directly onto your user account."
                                font.family: "Sora"; font.pixelSize: 12
                                color: wiz.pal.onSurface || "#F3EEF9"
                            }
                            HubChip {
                                text: hub.isZedInstalled() ? "Reinstall / Update Zed" : "Install Zed (zed.dev)"
                                active: !hub.isZedInstalled()
                                onClicked: hub.installOfficialZed()
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // Bottom Wizard Navigation Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                color: wiz.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 1; color: wiz.pal.outlineVariant || "#3F3168"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20

                    HubChip {
                        text: wiz.step > 0 ? "Back" : "Skip Tour"
                        onClicked: {
                            if (wiz.step > 0) {
                                wiz.step -= 1;
                            } else {
                                hub.markWelcomed();
                                wiz.close();
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: `Step ${wiz.step + 1} of ${wiz.totalSteps} · ${wiz.stepTitles[wiz.step]}`
                        font.family: "Sora"; font.pixelSize: 11
                        color: wiz.pal.onSurfaceVariant || "#C9BBE3"
                    }

                    Item { Layout.fillWidth: true }

                    HubChip {
                        text: wiz.step < wiz.totalSteps - 1 ? "Continue" : "Finish Setup"
                        active: true
                        onClicked: {
                            if (wiz.step < wiz.totalSteps - 1) {
                                wiz.step += 1;
                            } else {
                                hub.markWelcomed();
                                wiz.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
