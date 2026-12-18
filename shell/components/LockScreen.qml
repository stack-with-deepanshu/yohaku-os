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
    property real introProgress: 0.0

    onLockedChanged: {
        if (locked) {
            statusMsg = "";
            pwdInput.text = "";
            introProgress = 0.0;
            lockIntroAnim.restart();
            pwdInput.forceActiveFocus();
        }
    }

    NumberAnimation {
        id: lockIntroAnim
        target: lockRoot
        property: "introProgress"
        from: 0.0
        to: 1.0
        duration: 620
        easing.type: Easing.OutCubic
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
        id: lockSurface
        color: Theme.surface

        Image {
            anchors.fill: parent
            source: ShellState.locked
                    ? (Theme.wallpaperPath.startsWith("/") ? ("file://" + Theme.wallpaperPath) : Theme.wallpaperPath)
                    : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: Math.max(1280, Math.round((lockSurface.screen ? lockSurface.screen.width : 1920) * ((lockSurface.screen && lockSurface.screen.devicePixelRatio) ? lockSurface.screen.devicePixelRatio : 1)))
            sourceSize.height: Math.max(720, Math.round((lockSurface.screen ? lockSurface.screen.height : 1080) * ((lockSurface.screen && lockSurface.screen.devicePixelRatio) ? lockSurface.screen.devicePixelRatio : 1)))
            asynchronous: true
            cache: true
            smooth: true
            opacity: Theme.isDark ? 0.94 : 0.98
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.colorWithAlpha(Theme.surface, Theme.isDark ? 0.24 : 0.08) }
                GradientStop { position: 0.5; color: Theme.colorWithAlpha(Theme.surface, Theme.isDark ? 0.14 : 0.04) }
                GradientStop { position: 1.0; color: Theme.colorWithAlpha(Theme.surface, Theme.isDark ? 0.28 : 0.12) }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 24
            width: 340
            opacity: lockRoot.introProgress
            scale: 0.94 + 0.06 * lockRoot.introProgress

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
                color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.86)
                border.width: 1
                border.color: Theme.outlineVariant

                ColumnLayout {
                    id: cardCol
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    Column {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 48
                            height: 48
                            radius: 14
                            color: Theme.colorWithAlpha(Theme.primary, 0.14)
                            border.width: 1
                            border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.7)
                            Image {
                                anchors.centerIn: parent
                                width: 32
                                height: 32
                                source: Theme.brandMonoMark
                                sourceSize: Qt.size(48, 48)
                                fillMode: Image.PreserveAspectFit
                                mipmap: true
                                smooth: true
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Theme.showUserOnLockScreen ? (Theme.shellCfg.userName || Quickshell.env("USER") || "User") : "Session Locked"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: Theme.fgOnSurface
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

        // Apple-style pre-lock monochrome YohakuOS entrance overlay
        Rectangle {
            anchors.fill: parent
            visible: lockRoot.introProgress < 0.99
            opacity: lockRoot.introProgress < 0.45 ? 1.0 : Math.max(0.0, 1.0 - (lockRoot.introProgress - 0.45) / 0.55)
            color: Theme.isDark ? "#080612" : "#F8F6FC"
            z: 50

            Column {
                anchors.centerIn: parent
                spacing: 12
                scale: 0.86 + 0.14 * Math.min(1.0, lockRoot.introProgress * 1.4)

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 240
                    height: 140
                    source: Theme.brandMonoSplash
                    sourceSize: Qt.size(320, 188)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
        }
    }
}
