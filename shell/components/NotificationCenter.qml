import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../services"
import "widgets"

Scope {
    id: notifScope

    required property var screen

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        onNotification: (notif) => {
            notif.tracked = true;
        }
    }

    // Live Popup Toasts + Notification History Drawer
    PanelWindow {
        screen: notifScope.screen
        visible: server.trackedNotifications.values.length > 0 || ShellState.notificationsOpen

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-notifications"

        anchors {
            top: true
            right: true
        }
        margins {
            top: 46
            right: 16
        }

        implicitWidth: 360
        implicitHeight: Math.min(540, notifCol.implicitHeight + 24)
        color: "transparent"

        ColumnLayout {
            id: notifCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 10

            // Drawer Header when explicitly opened
            Rectangle {
                visible: ShellState.notificationsOpen
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: Theme.radiusLg
                color: Theme.surfaceLowest
                border.width: 1
                border.color: Theme.outlineVariant

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    Text {
                        Layout.fillWidth: true
                        text: "Notifications"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: Theme.fgOnSurface
                    }
                    YohakuChip {
                        visible: server.trackedNotifications.values.length > 0
                        text: "Clear All"
                        onClicked: {
                            const vals = server.trackedNotifications.values.slice();
                            for (let i = 0; i < vals.length; ++i) vals[i].dismiss();
                        }
                    }
                }
            }

            // Empty State
            Rectangle {
                visible: ShellState.notificationsOpen && server.trackedNotifications.values.length === 0
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                radius: Theme.radiusLg
                color: Theme.surfaceLowest
                border.width: 1
                border.color: Theme.outlineVariant

                Text {
                    anchors.centerIn: parent
                    text: "All caught up — quiet workspace"
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    color: Theme.fgOnSurfaceVariant
                }
            }

            Repeater {
                model: server.trackedNotifications
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: cardCol.implicitHeight + 24
                    radius: Theme.radiusLg
                    color: Theme.surfaceLowest
                    border.width: 1
                    border.color: modelData.urgency === NotificationUrgency.Critical
                                  ? Theme.error : Theme.outlineVariant

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: modelData.appName || "System"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.primary
                            }
                            Rectangle {
                                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 11
                                color: closeNotifMa.containsMouse ? Theme.surfaceHigh : "transparent"
                                YohakuGlyph { anchors.centerIn: parent; icon: "close"; size: 14; color: Theme.fgOnSurfaceVariant }
                                MouseArea {
                                    id: closeNotifMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: modelData.dismiss()
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.summary
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Theme.fgOnSurface
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            visible: modelData.body !== ""
                            Layout.fillWidth: true
                            text: modelData.body
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            color: Theme.fgOnSurfaceVariant
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
}
