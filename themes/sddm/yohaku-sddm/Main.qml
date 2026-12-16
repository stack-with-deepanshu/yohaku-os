import QtQuick
import QtQuick.Layouts
import SddmComponents 2.0

Rectangle {
    id: root
    width: 1366
    height: 768
    color: config.themeMode === "moss" ? "#101413" : "#F7FAF8"

    readonly property bool isDark: config.themeMode === "moss"
    readonly property color primary: isDark ? "#79DB8D" : "#00652C"
    readonly property color fgOnPrimary: isDark ? "#003916" : "#FFFFFF"
    readonly property color surfaceLowest: isDark ? "#0B0F0E" : "#FFFFFF"
    readonly property color surfaceLow: isDark ? "#181C1B" : "#F1F4F2"
    readonly property color surfaceHigh: isDark ? "#272B2A" : "#E6E9E7"
    readonly property color fgOnSurface: isDark ? "#E0E3E1" : "#181C1B"
    readonly property color fgOnSurfaceVariant: isDark ? "#BECABC" : "#3F493F"
    readonly property color outlineVariant: isDark ? "#3F493F" : "#BECABC"

    property int sessionIdx: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property int userIdx: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string errorText: ""

    function performLogin() {
        var idx = userModel.index(root.userIdx, 0);
        var u = userModel.data(idx, Qt.UserRole + 1) || userModel.lastUser || "";
        root.errorText = "";
        sddm.login(u, passwordField.text, root.sessionIdx);
    }

    Image {
        anchors.fill: parent
        source: config.background || "/usr/share/backgrounds/yohaku/mineral-sculptural.svg"
        fillMode: Image.PreserveAspectCrop
        opacity: root.isDark ? 0.34 : 0.92
    }

    // Subtle Caelestia-style outer frame border around login screen
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 8
        border.color: root.surfaceLow
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.errorText = "Authentication failed. Please try again.";
            passwordField.text = "";
            passwordField.forceActiveFocus();
        }
    }

    // Top Capsule: Hostname & Clock
    Rectangle {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 24
        height: 40
        width: topRow.implicitWidth + 32
        radius: 9999
        color: root.surfaceLow
        border.width: 1
        border.color: root.outlineVariant

        Row {
            id: topRow
            anchors.centerIn: parent
            spacing: 14
            Text {
                text: sddm.hostName || "YohakuOS"
                font.family: config.fontUi || "Sora"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.primary
            }
            Rectangle { width: 1; height: 14; color: root.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
            Text {
                id: clockLbl
                text: Qt.formatDateTime(new Date(), "ddd MMM d · HH:mm")
                font.family: config.fontMono || "Red Hat Mono"
                font.pixelSize: 12
                color: root.fgOnSurface
                Timer {
                    interval: 10000
                    running: true
                    repeat: true
                    onTriggered: clockLbl.text = Qt.formatDateTime(new Date(), "ddd MMM d · HH:mm")
                }
            }
        }
    }

    // Center Login Card
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(390, parent.width - 48)
        height: loginCol.implicitHeight + 56
        radius: 24
        color: root.surfaceLowest
        border.width: 1
        border.color: root.outlineVariant

        ColumnLayout {
            id: loginCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 16

            Column {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "YohakuOS"
                    font.family: config.fontDisplay || "Ubuntu Sans"
                    font.pixelSize: 28
                    font.weight: Font.Bold
                    color: root.primary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Sign in to your desktop session"
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 12
                    color: root.fgOnSurfaceVariant
                }
            }

            // User Selector
            ComboBox {
                id: userBox
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                model: userModel
                index: root.userIdx
                color: root.surfaceLow
                borderColor: root.outlineVariant
                focusColor: root.primary
                hoverColor: root.surfaceHigh
                menuColor: root.surfaceLowest
                textColor: root.fgOnSurface
                arrowColor: root.fgOnSurfaceVariant
                font.family: config.fontUi || "Sora"
                font.pixelSize: 13
                onIndexChanged: root.userIdx = index
            }

            // Password Input
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 12
                color: root.surfaceLow
                border.width: passwordField.activeFocus ? 2 : 1
                border.color: passwordField.activeFocus ? root.primary : root.outlineVariant

                TextInput {
                    id: passwordField
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    focus: true
                    clip: true
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 14
                    color: root.fgOnSurface
                    selectionColor: root.primary
                    selectedTextColor: root.fgOnPrimary
                    onAccepted: root.performLogin()
                    Component.onCompleted: passwordField.forceActiveFocus()
                }

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: Text.AlignVCenter
                    visible: passwordField.text.length === 0
                    text: "Password"
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 14
                    color: root.fgOnSurfaceVariant
                    opacity: 0.72
                }
            }

            Text {
                visible: root.errorText !== ""
                Layout.alignment: Qt.AlignHCenter
                text: root.errorText
                font.family: config.fontUi || "Sora"
                font.pixelSize: 12
                color: "#BA1A1A"
            }

            // Session Selector + Login Button
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ComboBox {
                    id: sessionBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    model: sessionModel
                    index: root.sessionIdx
                    color: root.surfaceLow
                    borderColor: root.outlineVariant
                    focusColor: root.primary
                    hoverColor: root.surfaceHigh
                    menuColor: root.surfaceLowest
                    textColor: root.fgOnSurface
                    arrowColor: root.fgOnSurfaceVariant
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 12
                    onIndexChanged: root.sessionIdx = index
                }

                Rectangle {
                    Layout.preferredWidth: unlockLbl.implicitWidth + 28
                    Layout.preferredHeight: 38
                    radius: 9999
                    color: unlockArea.containsMouse ? Qt.darker(root.primary, 1.08) : root.primary
                    Text {
                        id: unlockLbl
                        anchors.centerIn: parent
                        text: "Unlock"
                        font.family: config.fontUi || "Sora"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: root.fgOnPrimary
                    }
                    MouseArea {
                        id: unlockArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.performLogin()
                    }
                }
            }
        }
    }

    // Bottom Power Capsule
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 28
        width: pwrRow.implicitWidth + 24
        height: 44
        radius: 9999
        color: root.surfaceLow
        border.width: 1
        border.color: root.outlineVariant

        Row {
            id: pwrRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                visible: sddm.canSuspend
                width: sleepLbl.implicitWidth + 22
                height: 30
                radius: 9999
                color: sleepArea.containsMouse ? root.surfaceHigh : "transparent"
                Text {
                    id: sleepLbl
                    anchors.centerIn: parent
                    text: "Sleep"
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 12
                    color: root.fgOnSurface
                }
                MouseArea {
                    id: sleepArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.suspend()
                }
            }

            Rectangle {
                visible: sddm.canReboot
                width: rebootLbl.implicitWidth + 22
                height: 30
                radius: 9999
                color: rebootArea.containsMouse ? root.surfaceHigh : "transparent"
                Text {
                    id: rebootLbl
                    anchors.centerIn: parent
                    text: "Restart"
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 12
                    color: root.fgOnSurface
                }
                MouseArea {
                    id: rebootArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.reboot()
                }
            }

            Rectangle {
                visible: sddm.canPowerOff
                width: offLbl.implicitWidth + 22
                height: 30
                radius: 9999
                color: offArea.containsMouse ? root.surfaceHigh : "transparent"
                Text {
                    id: offLbl
                    anchors.centerIn: parent
                    text: "Power Off"
                    font.family: config.fontUi || "Sora"
                    font.pixelSize: 12
                    color: "#BA1A1A"
                }
                MouseArea {
                    id: offArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.powerOff()
                }
            }
        }
    }
}
