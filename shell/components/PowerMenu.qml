import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

PanelWindow {
    id: powerOverlay

    required property var modelData
    screen: modelData
    visible: ShellState.powerMenuOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-power-menu"
    WlrLayershell.keyboardFocus: ShellState.powerMenuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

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

    Rectangle {
        anchors.fill: parent
        topLeftRadius: 18
        topRightRadius: 18
        bottomRightRadius: 18
        bottomLeftRadius: 28
        color: Theme.colorWithAlpha(Theme.surface, Theme.isDark ? 0.56 : 0.48)
        border.width: 1
        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
        focus: ShellState.powerMenuOpen
        Keys.onEscapePressed: ShellState.powerMenuOpen = false

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.powerMenuOpen = false
        }

    Rectangle {
        anchors.centerIn: parent
        width: 560
        height: 184
        radius: Theme.radiusXl
        color: Theme.surfaceLowest
        border.width: 1
        border.color: Theme.outlineVariant

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 16

            Text {
                text: "Session & Power"
                font.family: Theme.fontDisplay
                font.pixelSize: 20
                font.weight: Font.DemiBold
                color: Theme.fgOnSurface
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: [
                        { id: "lock", icon: "lock", label: "Lock", cmd: [] },
                        { id: "suspend", icon: "bedtime", label: "Suspend", cmd: ["systemctl", "suspend"] },
                        { id: "logout", icon: "logout", label: "Log Out", cmd: ["mmsg", "dispatch", "quit"] },
                        { id: "reboot", icon: "restart_alt", label: "Restart", cmd: ["systemctl", "reboot"] },
                        { id: "poweroff", icon: "power_settings_new", label: "Shut Down", cmd: ["systemctl", "poweroff"] }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 92
                        radius: Theme.radiusMd
                        color: pMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceLow
                        border.width: 1
                        border.color: pMa.containsMouse ? Theme.primary : Theme.outlineVariant

                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            YohakuGlyph {
                                anchors.horizontalCenter: parent.horizontalCenter
                                icon: modelData.icon
                                size: 26
                                color: modelData.id === "poweroff" ? Theme.error : Theme.primary
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Theme.fgOnSurface
                            }
                        }

                        MouseArea {
                            id: pMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellState.powerMenuOpen = false;
                                if (modelData.id === "lock") {
                                    ShellState.locked = true;
                                } else {
                                    Quickshell.execDetached(modelData.cmd);
                                }
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
