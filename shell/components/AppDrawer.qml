import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../services"
import "widgets"

// macOS Launchpad-inspired frosted glass App Launcher.
// Translucent overlay triggers SceneFX Kawase blur across live windows & wallpaper underneath.
PanelWindow {
    id: drawer

    required property var modelData
    screen: modelData
    visible: ShellState.drawerOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-drawer"
    WlrLayershell.keyboardFocus: ShellState.drawerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: 36
        bottom: 8
        left: Theme.leftRailWidth
        right: 8
    }

    color: "transparent"

    property string searchQuery: ""
    property string activeCategory: "All"

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }

    readonly property var filteredApps: {
        const all = DesktopEntries.applications.values;
        const q = searchQuery.trim().toLowerCase();
        const cat = activeCategory;
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const app = all[i];
            if (app.noDisplay) continue;
            if (cat !== "All") {
                const cats = app.categories || [];
                const joined = cats.join(",").toLowerCase();
                if (cat === "Developer" && !joined.includes("development")) continue;
                if (cat === "Productivity" && !joined.includes("office") && !joined.includes("utility")) continue;
                if (cat === "System" && !joined.includes("system") && !joined.includes("settings")) continue;
            }
            if (q.length > 0) {
                const hay = (app.name + " " + app.genericName + " " + app.comment + " " + app.id).toLowerCase();
                if (!hay.includes(q)) continue;
            }
            out.push(app);
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: 18
        topRightRadius: 18
        bottomRightRadius: 18
        bottomLeftRadius: 28
        color: Theme.isDark
               ? Qt.rgba(0.05, 0.04, 0.11, 0.46)
               : Qt.rgba(0.96, 0.94, 0.99, 0.44)
        border.width: 1
        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.drawerOpen = false
        }

        Item {
            anchors.fill: parent
            anchors.topMargin: 28
            anchors.bottomMargin: 64
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            Keys.onEscapePressed: ShellState.drawerOpen = false

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width, 960)
            height: parent.height
            spacing: 22

            // Centered Launchpad Search Bar + Category Pills + Close
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        source: Theme.brandIcon
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Rectangle {
                        Layout.preferredWidth: Math.min(460, parent.width > 0 ? parent.width : 460)
                        implicitWidth: 420
                        Layout.preferredHeight: 42
                        radius: Theme.radiusPill
                        color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.72)
                        border.width: searchInput.activeFocus ? 2 : 1
                        border.color: searchInput.activeFocus ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.75)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 10

                            YohakuGlyph { icon: "search"; size: 18; color: Theme.primary }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                color: Theme.fgOnSurface
                                clip: true
                                onTextChanged: drawer.searchQuery = text
                                Keys.onEscapePressed: ShellState.drawerOpen = false
                                Keys.onReturnPressed: {
                                    if (drawer.filteredApps.length > 0) {
                                        drawer.filteredApps[0].execute();
                                        ShellState.drawerOpen = false;
                                    }
                                }

                                Text {
                                    visible: searchInput.text.length === 0
                                    text: "Search Launchpad..."
                                    font: searchInput.font
                                    color: Theme.fgOnSurfaceVariant
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 19
                        color: closeMa.containsMouse
                               ? Theme.colorWithAlpha(Theme.surfaceLowest, 0.85)
                               : Theme.colorWithAlpha(Theme.surfaceLowest, 0.55)
                        border.width: 1
                        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)
                        YohakuGlyph { anchors.centerIn: parent; icon: "close"; size: 18; color: Theme.fgOnSurface }
                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.drawerOpen = false
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Repeater {
                        model: ["All", "Productivity", "Developer", "System"]
                        delegate: YohakuChip {
                            required property string modelData
                            text: modelData === "All" ? "All Apps" : modelData
                            active: drawer.activeCategory === modelData
                            backgroundColor: active
                                             ? Theme.primary
                                             : Theme.colorWithAlpha(Theme.surfaceLowest, 0.58)
                            onClicked: drawer.activeCategory = modelData
                        }
                    }
                }
            }

            // macOS Launchpad Icon Grid floating directly on blurred backdrop
            GridView {
                id: appGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.max(138, Math.floor(width / Math.max(4, Math.floor(width / 156))))
                cellHeight: 128
                model: drawer.filteredApps

                delegate: Item {
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 8
                        radius: Theme.radiusLg
                        color: tileMa.containsMouse
                               ? Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.24 : 0.48)
                               : "transparent"
                        border.width: tileMa.containsMouse ? 1 : 0
                        border.color: Theme.colorWithAlpha(Theme.primary, 0.55)
                        scale: tileMa.containsMouse ? 1.04 : 1.0
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 18
                            spacing: 10

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 56; height: 56

                                Rectangle {
                                    visible: !modelData.icon
                                    anchors.fill: parent
                                    radius: 16
                                    color: Theme.colorWithAlpha(Theme.primary, 0.20)
                                    YohakuGlyph {
                                        anchors.centerIn: parent
                                        icon: "apps"
                                        size: 30
                                        color: Theme.primary
                                    }
                                }

                                IconImage {
                                    visible: modelData.icon !== ""
                                    anchors.centerIn: parent
                                    implicitSize: 52
                                    source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.name
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Theme.fgOnSurface
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                            }
                        }

                        MouseArea {
                            id: tileMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                modelData.execute();
                                ShellState.drawerOpen = false;
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
