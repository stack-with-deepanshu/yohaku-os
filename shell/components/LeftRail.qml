import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../services"
import "widgets"

// Caelestia-inspired sleek Left Navigation Rail (Overview, Workspaces 1..6, SystemTray, Vertical Clock, Power).
// Seamless with TopBar (36px) and Bottom Bezel (8px) via shared Theme.surfaceLow surface and inset hairline.
PanelWindow {
    id: rail

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-leftrail"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        top: true
        bottom: true
    }
    margins {
        top: 36
        bottom: 8
    }

    implicitWidth: 46
    color: Theme.surfaceLow

    property string hourText: Qt.formatDateTime(new Date(), "HH")
    property string minText: Qt.formatDateTime(new Date(), "mm")

    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            rail.hourText = Qt.formatDateTime(now, "HH");
            rail.minText = Qt.formatDateTime(now, "mm");
        }
    }

    // Inner viewport hairline (stops 18px from top/bottom to meet rounded CornerFillets cleanly)
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 18
        anchors.bottomMargin: 18
        width: 1
        color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 12

        // Top: Workspace Overview Trigger (single owner; App Drawer lives cleanly in Center Dock)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 32; height: 32; radius: 11
            color: ovBtnMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
            YohakuGlyph {
                anchors.centerIn: parent
                icon: "space_dashboard"
                size: 17
                color: ovBtnMa.containsMouse ? Theme.primary : Theme.fgOnSurfaceVariant
            }
            MouseArea {
                id: ovBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: MangoIpc.toggleOverview()
            }
        }

        // Caelestia Vertical Workspace Capsule Stack (1..6)
        Column {
            visible: Theme.showWorkspaces
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Repeater {
                model: MangoIpc.tags.slice(0, 6)
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isActive: modelData.is_active === true
                    readonly property bool hasClients: (modelData.client_count || 0) > 0

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 26
                    height: isActive ? 34 : 22
                    radius: 13
                    color: isActive
                           ? Theme.primary
                           : (wsRailMa.containsMouse ? Theme.surfaceHighest
                                                    : (hasClients ? Theme.surfaceHigh : Theme.surfaceContainer))

                    Behavior on height { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        anchors.centerIn: parent
                        text: String(modelData.index)
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.weight: isActive ? Font.Bold : Font.Medium
                        color: isActive ? Theme.fgOnPrimary : (hasClients ? Theme.fgOnSurface : Theme.fgOnSurfaceVariant)
                    }

                    MouseArea {
                        id: wsRailMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MangoIpc.switchTag(modelData.index)
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Bottom: Tray + Caelestia 2-Line Stacked Clock -> Notifications + Session Power Menu
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10

            Column {
                visible: SystemTray.items.values.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Repeater {
                    model: SystemTray.items
                    delegate: Item {
                        id: railTrayDel
                        required property var modelData
                        width: 26; height: 26
                        anchors.horizontalCenter: parent.horizontalCenter

                        Image {
                            anchors.centerIn: parent
                            width: 16; height: 16
                            source: modelData.icon
                            fillMode: Image.PreserveAspectFit
                        }

                        QsMenuAnchor {
                            id: railTrayMenu
                            anchor.item: railTrayDel
                            menu: modelData.menu
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                    railTrayMenu.open();
                                } else {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            // Caelestia Vertical Time Stack (click toggles Notifications)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 32
                height: 42
                radius: 11
                color: ShellState.notificationsOpen || railClkMa.containsMouse ? Theme.surfaceHigh : "transparent"

                Column {
                    anchors.centerIn: parent
                    spacing: -2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: rail.hourText
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: Theme.fgOnSurface
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: rail.minText
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.primary
                    }
                }

                MouseArea {
                    id: railClkMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.toggleNotifications()
                }
            }

            // Session / Power / Lock Menu Trigger
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 32; height: 32; radius: 11
                color: railPwrMa.containsMouse ? Theme.errorContainer : "transparent"
                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: "power_settings_new"
                    size: 17
                    color: railPwrMa.containsMouse ? Theme.error : Theme.fgOnSurfaceVariant
                }
                MouseArea {
                    id: railPwrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ShellState.togglePowerMenu()
                }
            }
        }
    }
}
