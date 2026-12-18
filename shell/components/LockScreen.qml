import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../services"
import "widgets"

WlSessionLock {
    id: lockRoot
    locked: ShellState.locked

    property string currentPassword: ""
    property string statusMsg: ""

    onLockedChanged: {
        if (locked) {
            statusMsg = "";
            pwdInput.text = "";
            pwdInput.forceActiveFocus();
        }
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(lockRoot.currentPassword);
            } else if (pam.message) {
                lockRoot.statusMsg = pam.message;
            }
        }
        onCompleted: (result) => {
            lockRoot.currentPassword = "";
            if (result === PamResult.Success) {
                lockRoot.statusMsg = "";
                ShellState.locked = false;
            } else {
                lockRoot.statusMsg = "Incorrect password — try again";
            }
        }
    }

    WlSessionLockSurface {
        color: Theme.surface

        Image {
            anchors.fill: parent
            source: Theme.wallpaperPath.startsWith("/") ? ("file://" + Theme.wallpaperPath) : Theme.wallpaperPath
            fillMode: Image.PreserveAspectCrop
            opacity: Theme.isDark ? 0.30 : 0.72
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.colorWithAlpha(Theme.surface, Theme.isDark ? 0.65 : 0.45)
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 24
            width: 340

            Column {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4

                Text {
                    id: lockTime
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(new Date(), Theme.clock24h ? "HH:mm" : "hh:mm AP")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 72
                    font.weight: Font.Bold
                    color: Theme.fgOnSurface
                    Timer {
                        interval: 10000
                        running: ShellState.locked
                        repeat: true
                        onTriggered: lockTime.text = Qt.formatTime(new Date(), Theme.clock24h ? "HH:mm" : "hh:mm AP")
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(new Date(), "dddd, MMMM d")
                    font.family: Theme.fontUi
                    font.pixelSize: 16
                    color: Theme.fgOnSurfaceVariant
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cardCol.implicitHeight + 36
                radius: Theme.radiusXl
                color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.92)
                border.width: 1
                border.color: Theme.outlineVariant

                ColumnLayout {
                    id: cardCol
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Image {
                            width: 26
                            height: 15
                            source: Theme.brandEmblem
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: Theme.showUserOnLockScreen ? (Theme.shellCfg.userName || Quickshell.env("USER") || "User") : "Session Locked"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: Theme.fgOnSurface
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: Theme.radiusPill
                        color: Theme.surfaceLow
                        border.width: pwdInput.activeFocus ? 2 : 1
                        border.color: pwdInput.activeFocus ? Theme.primary : Theme.outlineVariant

                        TextInput {
                            id: pwdInput
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            font.family: Theme.fontUi
                            font.pixelSize: 13
                            color: Theme.fgOnSurface
                            focus: true
                            onAccepted: {
                                if (text.length > 0 && !pam.active) {
                                    lockRoot.currentPassword = text;
                                    text = "";
                                    lockRoot.statusMsg = "Authenticating...";
                                    pam.start();
                                }
                            }

                            Text {
                                visible: pwdInput.text.length === 0
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Enter password to unlock"
                                font: pwdInput.font
                                color: Theme.fgOnSurfaceVariant
                            }
                        }
                    }

                    Text {
                        visible: lockRoot.statusMsg !== ""
                        Layout.alignment: Qt.AlignHCenter
                        text: lockRoot.statusMsg
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        color: lockRoot.statusMsg.includes("Incorrect") ? Theme.error : Theme.primary
                    }

                    Rectangle {
                        visible: ShellState.unreadNotificationCount > 0
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: Theme.radiusPill
                        color: Theme.surfaceLow
                        border.width: 1
                        border.color: Theme.outlineVariant

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 8
                            YohakuGlyph { icon: "notifications"; size: 15; color: Theme.primary }
                            Text {
                                Layout.fillWidth: true
                                text: Theme.notifOnLockScreen
                                      ? (ShellState.unreadNotificationCount === 1 && ShellState.latestNotificationSummary !== ""
                                         ? ShellState.latestNotificationSummary
                                         : `${ShellState.unreadNotificationCount} notifications waiting`)
                                      : `${ShellState.unreadNotificationCount} hidden notifications`
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
