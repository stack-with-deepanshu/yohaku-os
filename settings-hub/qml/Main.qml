import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"
import "pages"

// Standalone macOS System Settings-style unified app (combines Control Center + OS & Shell settings).
// Uses native MangoWC floating titlebar controls (no duplicate QML min/max/close buttons).
ApplicationWindow {
    id: win

    visible: true
    width: 1020
    height: 680
    minimumWidth: 840
    minimumHeight: 540
    title: "System Settings"
    color: pal.background || "#F7FAF8"

    readonly property var pal: hub.palette
    readonly property var cfg: hub.settings
    readonly property var info: hub.systemInfo
    property int currentSection: hub.requestedSection
    property string searchQuery: ""

    Connections {
        target: hub
        function onRequestedSectionChanged() {
            win.currentSection = hub.requestedSection;
        }
    }

    readonly property var navItems: [
        { idx: 0, title: "Control Center", icon: "tune", badge: "#00652C", keys: "control center hub quick wifi bluetooth volume brightness theme float tile power" },
        { idx: 1, title: "Appearance & Wallpaper", icon: "palette", badge: "#5856D6", keys: "appearance theme mineral moss dark light wallpaper picture accent matugen font icon" },
        { idx: 2, title: "Animations & Effects", icon: "animation", badge: "#FF9500", keys: "animations motion duration speed zoom slide fade blur shadow corner radius scenefx" },
        { idx: 3, title: "Desktop, Dock & Menu", icon: "dock_to_bottom", badge: "#0D9488", keys: "dock bar global menu dynamic island greeting launcher workspaces" },
        { idx: 4, title: "Windowing & Trackpad", icon: "grid_view", badge: "#007AFF", keys: "windowing mango mutter tile float layout gaps border snap trackpad scroll tap" },
        { idx: 5, title: "Network & Bluetooth", icon: "wifi", badge: "#0284C7", keys: "network wifi ssid password bluetooth devices" },
        { idx: 6, title: "Sound & Displays", icon: "volume_up", badge: "#E11D48", keys: "sound volume mute audio pipewire display scale monitor resolution night light" },
        { idx: 7, title: "Power, Vault & About", icon: "bolt", badge: "#16A34A", keys: "power battery lock snapshot timeshift vault system info about kernel os" }
    ]

    readonly property var filteredNav: {
        const q = searchQuery.trim().toLowerCase();
        if (!q) return navItems;
        const out = [];
        for (let i = 0; i < navItems.length; ++i) {
            const it = navItems[i];
            if (it.title.toLowerCase().includes(q) || it.keys.includes(q)) {
                out.push(it);
            }
        }
        return out;
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ============================================================
        // LEFT: macOS System Settings Sidebar
        // ============================================================
        Rectangle {
            Layout.preferredWidth: 256
            Layout.fillHeight: true
            color: pal.surfaceLow || "#F1F4F2"

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: pal.outlineVariant || "#BECABC"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // User / System Badge
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Image {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38
                        source: {
                            const tid = pal.id || "twilight";
                            if (tid === "sakura" || tid === "mineral") return "qrc:/brand/icon-mineral.png";
                            if (tid === "moss") return "qrc:/brand/icon-moss.png";
                            return "qrc:/brand/icon-scenic.png";
                        }
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: "System Settings"
                            font.family: "Ubuntu Sans"
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            color: pal.onSurface || "#181C1B"
                        }
                        Text {
                            text: (info.hostname || "YohakuOS") + " · " + (pal.shortLabel || (hub.isDark ? "Twilight" : "Sakura"))
                            font.family: "Sora"
                            font.pixelSize: 11
                            color: pal.onSurfaceVariant || "#3F493F"
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }
                }

                // Sidebar Search Box
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 10
                    color: pal.surfaceLowest || "#FFFFFF"
                    border.width: searchBox.activeFocus ? 2 : 1
                    border.color: searchBox.activeFocus ? (pal.primary || "#00652C") : (pal.outlineVariant || "#BECABC")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            text: "search"
                            font.family: "Material Symbols Outlined"
                            font.pixelSize: 16
                            color: pal.onSurfaceVariant || "#3F493F"
                        }

                        TextInput {
                            id: searchBox
                            Layout.fillWidth: true
                            font.family: "Sora"
                            font.pixelSize: 12
                            color: pal.onSurface || "#181C1B"
                            clip: true
                            onTextChanged: win.searchQuery = text

                            Text {
                                visible: searchBox.text.length === 0
                                text: "Search settings..."
                                font: searchBox.font
                                color: pal.onSurfaceVariant || "#3F493F"
                                opacity: 0.7
                            }
                        }
                    }
                }

                // Scrollable macOS Badge Category List
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: win.filteredNav
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: win.currentSection === modelData.idx

                                Layout.fillWidth: true
                                height: 38
                                radius: 10
                                color: selected ? (pal.primary || "#00652C")
                                                : (navMa.containsMouse ? (pal.surfaceHigh || "#E6E9E7") : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 7
                                        color: selected ? "#FFFFFF" : modelData.badge

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.icon
                                            font.family: "Material Symbols Outlined"
                                            font.pixelSize: 15
                                            color: selected ? modelData.badge : "#FFFFFF"
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        font.family: "Sora"
                                        font.pixelSize: 12
                                        font.weight: selected ? Font.DemiBold : Font.Normal
                                        color: selected ? (pal.onPrimary || "#FFFFFF") : (pal.onSurface || "#181C1B")
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentSection = modelData.idx
                                }
                            }
                        }
                    }
                }

                // Footer Quick Light/Dark Toggle
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 12
                    color: pal.surfaceContainer || "#EBEFED"
                    border.width: 1
                    border.color: pal.outlineVariant || "#BECABC"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        Text {
                            Layout.fillWidth: true
                            text: pal.label || (hub.isDark ? "Twilight Dusk" : "Sakura Dawn")
                            font.family: "Sora"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: pal.onSurface || "#181C1B"
                        }
                        HubChip {
                            text: hub.isDark ? "Light" : "Dark"
                            active: true
                            onClicked: hub.toggleTheme()
                        }
                    }
                }
            }
        }

        // ============================================================
        // RIGHT: Unified Settings Content Area (No duplicate min/max/close buttons)
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Drag header + Section Title + Live Sync Pill
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                color: pal.background || "#F7FAF8"

                DragHandler {
                    onActiveChanged: {
                        if (active) {
                            win.startSystemMove();
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 28
                    anchors.rightMargin: 24
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: win.navItems[win.currentSection].title
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        color: pal.onSurface || "#181C1B"
                    }

                    HubChip {
                        text: "Live Sync"
                        active: false
                        onClicked: hub.reloadState()
                    }
                }
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true

                StackLayout {
                    width: parent.width
                    currentIndex: win.currentSection

                    ControlCenterPage {}
                    AppearancePage {}
                    AnimationsPage {}
                    ShellDockPage {}
                    WindowingPage {}
                    NetworkBluetoothPage {}
                    SoundDisplayPage {}
                    PowerVaultPage {}
                }
            }
        }
    }
}
