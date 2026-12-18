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

    readonly property string brandIconPath: "/usr/share/yohaku/brand/logos/" + (
        root.isDark ? "yohaku-mark-mono-white.svg" : "yohaku-mark-mono-dark.svg"
    )
    readonly property string monoSplashPath: "/usr/share/yohaku/brand/logos/" + (
        root.isDark ? "yohaku-logo-mono-white.svg" : "yohaku-logo-mono-dark.svg"
    )
    readonly property color pillBg: root.isDark ? Qt.rgba(0.11, 0.09, 0.21, 0.78) : Qt.rgba(0.97, 0.96, 1.0, 0.86)
    readonly property color cardBg: root.isDark ? Qt.rgba(0.06, 0.05, 0.12, 0.82) : Qt.rgba(0.99, 0.98, 1.0, 0.88)

    property int sessionIdx: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property int userIdx: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property bool userMenuOpen: false
    property bool sessionMenuOpen: false
    property string errorText: ""
    property real bootIntro: 0.0

    Component.onCompleted: bootIntroAnim.restart()

    NumberAnimation {
        id: bootIntroAnim
        target: root
        property: "bootIntro"
        from: 0.0
        to: 1.0
        duration: 680
        easing.type: Easing.OutCubic
    }

    function performLogin() {
        var idx = userModel.index(root.userIdx, 0);
        var u = userModel.data(idx, Qt.UserRole + 1) || userProxy.currentText || userModel.lastUser || "";
        root.errorText = "";
        sddm.login(u, passwordField.text, root.sessionIdx);
    }

    // Hidden model proxies guarantee display names match SDDM C++ roles across versions
    ComboBox {
        id: userProxy
        visible: false
        width: 0
        height: 0
        model: userModel
        index: root.userIdx
    }

    ComboBox {
        id: sessionProxy
        visible: false
        width: 0
        height: 0
        model: sessionModel
        index: root.sessionIdx
    }

    Image {
        anchors.fill: parent
        source: config.background || "/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
        opacity: root.isDark ? 0.95 : 0.98
    }

    // Subtle atmospheric vignette preserving full live wallpaper clarity
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.isDark ? Qt.rgba(0.04, 0.03, 0.09, 0.24) : Qt.rgba(0.98, 0.97, 1.0, 0.08) }
            GradientStop { position: 0.5; color: root.isDark ? Qt.rgba(0.04, 0.03, 0.09, 0.14) : Qt.rgba(0.98, 0.97, 1.0, 0.04) }
            GradientStop { position: 1.0; color: root.isDark ? Qt.rgba(0.04, 0.03, 0.09, 0.28) : Qt.rgba(0.98, 0.97, 1.0, 0.12) }
        }
    }

    // Outside click dismisses any open dropdown menu
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            root.userMenuOpen = false;
            root.sessionMenuOpen = false;
            passwordField.forceActiveFocus();
        }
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
        color: root.pillBg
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
        id: loginCard
        z: (root.userMenuOpen || root.sessionMenuOpen) ? 20 : 1
        anchors.centerIn: parent
        width: Math.min(400, parent.width - 48)
        height: loginCol.implicitHeight + 56
        radius: 26
        color: root.cardBg
        border.width: 1
        border.color: root.outlineVariant

        // SDDM Pre-Greeter Apple-style Monochrome Reveal
        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.userMenuOpen = false;
                root.sessionMenuOpen = false;
                passwordField.forceActiveFocus();
            }
        }

        ColumnLayout {
            id: loginCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 14

            Column {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64
                    height: 64
                    radius: 18
                    color: Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(root.outlineVariant.r, root.outlineVariant.g, root.outlineVariant.b, 0.7)
                    Image {
                        anchors.centerIn: parent
                        width: 50
                        height: 50
                        source: root.brandIconPath
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                        smooth: true
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "YohakuOS"
                    font.family: config.fontDisplay || "Ubuntu Sans"
                    font.pixelSize: 25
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

            // Rounded Pill User Selector (replaces boxy legacy ComboBox)
            Item {
                id: userSelectorWrap
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                z: root.userMenuOpen ? 30 : 1

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: userPillMa.containsMouse || root.userMenuOpen ? root.surfaceHigh : root.surfaceLow
                    border.width: root.userMenuOpen ? 2 : 1
                    border.color: root.userMenuOpen ? root.primary : root.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 12
                            color: Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: ((userProxy.currentText || userModel.lastUser || "U").slice(0, 1)).toUpperCase()
                                font.family: config.fontUi || "Sora"
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: root.primary
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: userProxy.currentText || userModel.lastUser || "User"
                            font.family: config.fontUi || "Sora"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: root.fgOnSurface
                            elide: Text.ElideRight
                        }

                        Text {
                            text: root.userMenuOpen ? "▲" : "▼"
                            font.pixelSize: 9
                            color: root.fgOnSurfaceVariant
                        }
                    }

                    MouseArea {
                        id: userPillMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.sessionMenuOpen = false;
                            root.userMenuOpen = !root.userMenuOpen;
                        }
                    }
                }

                // Rounded Floating User Dropdown Menu
                Rectangle {
                    visible: root.userMenuOpen
                    anchors.top: parent.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: userDropCol.implicitHeight + 12
                    radius: 16
                    color: root.surfaceLowest
                    border.width: 1
                    border.color: root.outlineVariant
                    z: 40

                    Column {
                        id: userDropCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 4

                        Repeater {
                            model: userModel
                            delegate: Rectangle {
                                readonly property string labelStr: (typeof model.realName !== "undefined" && model.realName)
                                                                   ? model.realName
                                                                   : (typeof model.name !== "undefined" ? model.name : ("User " + (index + 1)))
                                width: userDropCol.width
                                height: 36
                                radius: 11
                                color: (index === root.userIdx)
                                       ? Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.16)
                                       : (uRowMa.containsMouse ? root.surfaceHigh : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text {
                                        Layout.fillWidth: true
                                        text: labelStr
                                        font.family: config.fontUi || "Sora"
                                        font.pixelSize: 13
                                        font.weight: index === root.userIdx ? Font.DemiBold : Font.Normal
                                        color: index === root.userIdx ? root.primary : root.fgOnSurface
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: index === root.userIdx
                                        text: "●"
                                        font.pixelSize: 9
                                        color: root.primary
                                    }
                                }

                                MouseArea {
                                    id: uRowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.userIdx = index;
                                        root.userMenuOpen = false;
                                        passwordField.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Password Input
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 14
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
                z: root.sessionMenuOpen ? 30 : 1

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: sessPillMa.containsMouse || root.sessionMenuOpen ? root.surfaceHigh : root.surfaceLow
                        border.width: root.sessionMenuOpen ? 2 : 1
                        border.color: root.sessionMenuOpen ? root.primary : root.outlineVariant

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: sessionProxy.currentText || "YohakuOS"
                                font.family: config.fontUi || "Sora"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: root.fgOnSurface
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.sessionMenuOpen ? "▲" : "▼"
                                font.pixelSize: 9
                                color: root.fgOnSurfaceVariant
                            }
                        }

                        MouseArea {
                            id: sessPillMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.userMenuOpen = false;
                                root.sessionMenuOpen = !root.sessionMenuOpen;
                            }
                        }
                    }

                    // Rounded Floating Session Dropdown Menu
                    Rectangle {
                        visible: root.sessionMenuOpen
                        anchors.top: parent.bottom
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: sessDropCol.implicitHeight + 12
                        radius: 16
                        color: root.surfaceLowest
                        border.width: 1
                        border.color: root.outlineVariant
                        z: 40

                        Column {
                            id: sessDropCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 6
                            spacing: 4

                            Repeater {
                                model: sessionModel
                                delegate: Rectangle {
                                    readonly property string sessStr: (typeof model.name !== "undefined" && model.name)
                                                                      ? model.name
                                                                      : ("Session " + (index + 1))
                                    width: sessDropCol.width
                                    height: 34
                                    radius: 10
                                    color: (index === root.sessionIdx)
                                           ? Qt.rgba(root.primary.r, root.primary.g, root.primary.b, 0.16)
                                           : (sRowMa.containsMouse ? root.surfaceHigh : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        Text {
                                            Layout.fillWidth: true
                                            text: sessStr
                                            font.family: config.fontUi || "Sora"
                                            font.pixelSize: 12
                                            font.weight: index === root.sessionIdx ? Font.DemiBold : Font.Normal
                                            color: index === root.sessionIdx ? root.primary : root.fgOnSurface
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            visible: index === root.sessionIdx
                                            text: "●"
                                            font.pixelSize: 9
                                            color: root.primary
                                        }
                                    }

                                    MouseArea {
                                        id: sRowMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.sessionIdx = index;
                                            root.sessionMenuOpen = false;
                                            passwordField.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: unlockLbl.implicitWidth + 32
                    Layout.preferredHeight: 40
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
        color: root.pillBg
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

    // Apple-style monochrome logo login entrance curtain
    Rectangle {
        anchors.fill: parent
        visible: root.bootIntro < 0.99
        opacity: root.bootIntro < 0.45 ? 1.0 : Math.max(0.0, 1.0 - (root.bootIntro - 0.45) / 0.55)
        color: root.isDark ? "#080612" : "#F8F6FC"
        z: 100

        Image {
            anchors.centerIn: parent
            width: 260
            height: 152
            source: root.monoSplashPath
            fillMode: Image.PreserveAspectFit
            smooth: true
            scale: 0.86 + 0.14 * Math.min(1.0, root.bootIntro * 1.4)
        }
    }
}
