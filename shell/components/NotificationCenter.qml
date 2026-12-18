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
    property bool toastActive: false

    Timer {
        id: toastTimer
        repeat: false
        onTriggered: notifScope.toastActive = false
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        onNotification: (notif) => {
            notif.tracked = true;
            ShellState.unreadNotificationCount = server.trackedNotifications.values.length;
            ShellState.latestNotificationSummary = notif.appName ? `${notif.appName}: ${notif.summary}` : notif.summary;
            if (!Theme.dndEnabled) {
                if (!ShellState.locked) {
                    notifScope.toastActive = true;
                    if (Theme.notifTimeoutSec > 0) {
                        toastTimer.interval = Theme.notifTimeoutSec * 1000;
                        toastTimer.restart();
                    } else {
                        toastTimer.stop();
                    }
                }
                if (Theme.soundFeedback) {
                    Quickshell.execDetached(["sh", "-c",
                        "[ -f /usr/share/sounds/freedesktop/stereo/message-new-instant.oga ] && (command -v pw-play >/dev/null && pw-play /usr/share/sounds/freedesktop/stereo/message-new-instant.oga || (command -v paplay >/dev/null && paplay /usr/share/sounds/freedesktop/stereo/message-new-instant.oga)) || true"]);
                }
            }
        }
    }

    Connections {
        target: server.trackedNotifications
        function onValuesChanged() {
            ShellState.unreadNotificationCount = server.trackedNotifications.values.length;
            if (ShellState.unreadNotificationCount === 0) {
                ShellState.latestNotificationSummary = "";
            }
        }
    }

    function activateNotificationCard(notif: var): void {
        if (!notif) return;
        const acts = notif.actions || [];
        for (let i = 0; i < acts.length; ++i) {
            if (acts[i].identifier === "default") {
                acts[i].invoke();
                ShellState.notificationsOpen = false;
                notifScope.toastActive = false;
                return;
            }
        }
        const appHint = String(notif.desktopEntry || notif.appName || "").toLowerCase();
        if (appHint !== "") {
            const tls = ToplevelManager.toplevels.values || [];
            for (let i = 0; i < tls.length; ++i) {
                const aid = String(tls[i].appId || "").toLowerCase();
                if (aid !== "" && (aid === appHint || aid.includes(appHint) || appHint.includes(aid))) {
                    if (tls[i].minimized) tls[i].minimized = false;
                    tls[i].activate();
                    ShellState.notificationsOpen = false;
                    notifScope.toastActive = false;
                    return;
                }
            }
        }
        const sumLower = String(notif.summary || "").toLowerCase();
        if (appHint.includes("yohaku") && sumLower.includes("screenshot")) {
            Quickshell.execDetached(["yohaku", "screenshot", "folder"]);
        } else if (acts.length > 0) {
            acts[0].invoke();
        }
        ShellState.notificationsOpen = false;
        notifScope.toastActive = false;
    }

    // Live Popup Toasts + Notification History Drawer
    PanelWindow {
        screen: notifScope.screen
        visible: !ShellState.locked && (ShellState.notificationsOpen || (!Theme.dndEnabled && notifScope.toastActive && server.trackedNotifications.values.length > 0))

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
                        text: Theme.dndEnabled ? "Notifications (DND)" : "Notifications"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: Theme.fgOnSurface
                    }
                    YohakuChip {
                        iconName: Theme.dndEnabled ? "notifications_off" : "notifications_active"
                        text: Theme.dndEnabled ? "DND On" : "Focus"
                        active: Theme.dndEnabled
                        onClicked: Theme.setSetting("shell.dndEnabled", !Theme.dndEnabled)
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
                    color: cardClickMa.containsMouse ? Theme.surfaceLow : Theme.surfaceLowest
                    border.width: 1
                    border.color: modelData.urgency === NotificationUrgency.Critical
                                  ? Theme.error : (cardClickMa.containsMouse ? Theme.primary : Theme.outlineVariant)

                    MouseArea {
                        id: cardClickMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notifScope.activateNotificationCard(modelData)
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 12
                        spacing: 6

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
                                    onClicked: (mouse) => {
                                        mouse.accepted = true;
                                        modelData.dismiss();
                                    }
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

                        Flow {
                            visible: modelData.actions && modelData.actions.length > 0
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 6

                            Repeater {
                                model: modelData.actions || []
                                delegate: YohakuChip {
                                    required property var modelData
                                    visible: (modelData.text || "") !== ""
                                    text: modelData.text || "Open"
                                    active: modelData.identifier === "default"
                                    onClicked: {
                                        modelData.invoke();
                                        ShellState.notificationsOpen = false;
                                        notifScope.toastActive = false;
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
