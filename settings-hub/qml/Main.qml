import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"
import "pages"

// Standalone macOS System Settings-style unified app (combines Control Center + OS & Shell settings).
// Renders sleek native Minimize / Maximize / Close controls cleanly inside the unified header bar.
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
    property string toastMessage: ""

    Timer {
        id: toastHideTimer
        interval: 3200
        onTriggered: win.toastMessage = ""
    }

    Connections {
        target: hub
        function onRequestedSectionChanged() {
            win.currentSection = hub.requestedSection;
        }
        function onStatusBanner(message) {
            win.toastMessage = message;
            toastHideTimer.restart();
        }
    }

    readonly property var navItems: [
        { idx: 0, title: "Control Center", icon: "tune", badge: "#00652C", keys: "control center hub quick wifi bluetooth volume brightness theme float tile power screenshot focus dnd" },
        { idx: 1, title: "Appearance & Cursors", icon: "palette", badge: "#5856D6", keys: "appearance theme twilight sakura mineral moss dark light wallpaper picture accent font icon cursor pointer size" },
        { idx: 2, title: "Motion & Blur", icon: "animation", badge: "#FF9500", keys: "animations motion duration speed zoom slide fade blur shadow corner radius scenefx" },
        { idx: 3, title: "Desktop, Dock & Shot", icon: "dock_to_bottom", badge: "#0D9488", keys: "dock bar global menu dynamic island greeting launcher workspaces pinned apps screenshot region capture" },
        { idx: 4, title: "Windows & Spaces", icon: "grid_view", badge: "#007AFF", keys: "windowing mango mutter tile float layout gaps border snap hot corner workspaces names spaces" },
        { idx: 5, title: "Keyboard & Trackpad", icon: "keyboard", badge: "#6366F1", keys: "keyboard layout repeat delay numlock trackpad tap natural scroll speed mouse wheel shortcuts" },
        { idx: 6, title: "Notifications & Focus", icon: "notifications", badge: "#EC4899", keys: "notifications alerts focus dnd do not disturb timeout banner clock 24h menu bar date battery" },
        { idx: 7, title: "Wi-Fi & Bluetooth", icon: "wifi", badge: "#0284C7", keys: "network wifi ssid password disconnect bluetooth devices pair connect" },
        { idx: 8, title: "Sound & Displays", icon: "volume_up", badge: "#E11D48", keys: "sound volume mute audio output sink pipewire mic microphone input display scale monitor resolution refresh night light" },
        { idx: 9, title: "Privacy & Lock Screen", icon: "lock", badge: "#7C3AED", keys: "privacy lock screen password auto lock timeout sleep clipboard history clear username" },
        { idx: 10, title: "Battery & Time Vault", icon: "battery_5_bar", badge: "#16A34A", keys: "power battery health cycle ac suspend sleep snapshot timeshift vault shutdown reboot" },
        { idx: 11, title: "General & About", icon: "info", badge: "#475569", keys: "general about hostname rename date time ntp timezone default browser apps startup updates system doctor reload" },
        { idx: 12, title: "Accessibility", icon: "accessibility_new", badge: "#0EA5E9", keys: "accessibility a11y high contrast reduced motion text size cursor keyboard osk screen reader orca" }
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
        // RIGHT: Unified Settings Content Area (Integrated Window Controls)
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

                TapHandler {
                    onDoubleTapped: {
                        if (win.visibility === Window.Maximized) {
                            win.showNormal();
                        } else {
                            win.showMaximized();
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
                        text: win.navItems[Math.max(0, Math.min(win.navItems.length - 1, win.currentSection))].title
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        color: pal.onSurface || "#181C1B"
                    }

                    Rectangle {
                        visible: win.toastMessage !== ""
                        readonly property bool isErr: win.toastMessage.indexOf("Error:") === 0 || win.toastMessage.indexOf("failed") !== -1
                        implicitWidth: toastLbl.implicitWidth + 24
                        implicitHeight: 28
                        radius: 14
                        color: isErr ? (pal.errorContainer || "#FEE2E2") : (pal.primaryContainer || "#CFEFD4")
                        border.width: 1
                        border.color: isErr ? (pal.error || "#F43F5E") : (pal.outlineVariant || "#3F493F")
                        Text {
                            id: toastLbl
                            anchors.centerIn: parent
                            text: win.toastMessage
                            font.family: "Sora"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: parent.isErr ? (pal.onErrorContainer || "#7F1D1D") : (pal.onPrimaryContainer || "#00210A")
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.toastMessage = ""
                        }
                    }

                    HubChip {
                        text: "Live Sync"
                        active: false
                        onClicked: hub.reloadState()
                    }

                    // Integrated Window Controls (inside header bar — no external detached bar)
                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 7

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: minWinMa.containsMouse ? "#F59E0B" : Qt.rgba(0.96, 0.62, 0.04, 0.85)
                            Text {
                                anchors.centerIn: parent
                                text: "–"
                                font.family: "Sora"; font.pixelSize: 11; font.weight: Font.Bold
                                color: "#FFFFFF"
                            }
                            MouseArea {
                                id: minWinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.showMinimized()
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: maxWinMa.containsMouse ? "#10B981" : Qt.rgba(0.06, 0.72, 0.50, 0.85)
                            Rectangle {
                                anchors.centerIn: parent
                                width: 7; height: 7; radius: 1.5
                                color: "transparent"
                                border.width: 1.5
                                border.color: "#FFFFFF"
                            }
                            MouseArea {
                                id: maxWinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (win.visibility === Window.Maximized) {
                                        win.showNormal();
                                    } else {
                                        win.showMaximized();
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: clsWinMa.containsMouse ? "#F43F5E" : Qt.rgba(0.95, 0.25, 0.37, 0.88)
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Bold
                                color: "#FFFFFF"
                            }
                            MouseArea {
                                id: clsWinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.close()
                            }
                        }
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
                    InputDevicesPage {}
                    NotificationsFocusPage {}
                    NetworkBluetoothPage {}
                    SoundDisplayPage {}
                    PrivacySecurityPage {}
                    PowerVaultPage {}
                    GeneralAboutPage {}
                    AccessibilityPage {}
                }
            }
        }
    }
}
