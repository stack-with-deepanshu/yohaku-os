import QtQuick
import QtQuick.Layouts
import SddmComponents 2.0

Rectangle {
    id: root
    width: 1366
    height: 768
    readonly property string modeId: (config.themeMode || "twilight").toLowerCase()
    readonly property bool isDark: modeId === "twilight" || modeId === "moss" || modeId === "dark"
    readonly property color primary: modeId === "moss" ? "#79DB8D"
                                  : (modeId === "mineral" ? "#00652C"
                                  : (modeId === "sakura" ? "#B82E6F" : "#C48BFF"))
    readonly property color fgOnPrimary: modeId === "moss" ? "#003916"
                                      : (modeId === "twilight" ? "#220B45" : "#FFFFFF")
    readonly property color surfaceLowest: modeId === "moss" ? "#0B0F0E"
                                        : (modeId === "twilight" ? "#0B0819" : "#FFFFFF")
    readonly property color surfaceLow: modeId === "moss" ? "#181C1B"
                                     : (modeId === "twilight" ? "#171230"
                                     : (modeId === "sakura" ? "#F3EDF9" : "#F1F4F2"))
    readonly property color surfaceHigh: modeId === "moss" ? "#272B2A"
                                      : (modeId === "twilight" ? "#2B2254"
                                      : (modeId === "sakura" ? "#E3D7F0" : "#E6E9E7"))
    readonly property color fgOnSurface: modeId === "moss" ? "#E0E3E1"
                                      : (modeId === "twilight" ? "#F3EEF9"
                                      : (modeId === "sakura" ? "#1E163B" : "#181C1B"))
    readonly property color fgOnSurfaceVariant: modeId === "moss" ? "#BECABC"
                                             : (modeId === "twilight" ? "#C9BBE3"
                                             : (modeId === "sakura" ? "#4D3E6B" : "#3F493F"))
    readonly property color outlineVariant: modeId === "moss" ? "#3F493F"
                                         : (modeId === "twilight" ? "#3F3168"
                                         : (modeId === "sakura" ? "#CCBAE8" : "#BECABC"))

    color: modeId === "moss" ? "#101413"
         : (modeId === "twilight" ? "#100C22"
         : (modeId === "sakura" ? "#FAF7FD" : "#F7FAF8"))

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
        source: config.background || "/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"
        fillMode: Image.PreserveAspectCrop
        opacity: root.isDark ? 0.85 : 0.94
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
                spacing: 6
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 68
                    height: 36
                    source: "/usr/share/yohaku/brand/logos/yohaku-logo-twilight-emblem.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "YohakuOS"
                    font.family: config.fontDisplay || "Ubuntu Sans"
                    font.pixelSize: 26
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
