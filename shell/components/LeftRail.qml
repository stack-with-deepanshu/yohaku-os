import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../services"
import "widgets"

// Caelestia-inspired Left Navigation Rail:
// Top Overview + Workspaces 1..6 | Center Vertical Time-Dynamic / Custom Greeting | Bottom Tray & Stacked Clock
// (Bottom-left corner flows seamlessly into PowerCornerButton.)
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
    property int currentHour: new Date().getHours()

    readonly property string timeGreeting: {
        const h = rail.currentHour;
        if (h >= 5 && h < 12) return "Good morning";
        if (h >= 12 && h < 17) return "Good afternoon";
        if (h >= 17 && h < 21) return "Good evening";
        return "Midnight calm";
    }

    readonly property string greetingBannerText: {
        const user = Theme.shellCfg.userName || Quickshell.env("USER") || "Explorer";
        const base = `${rail.timeGreeting}, ${user}`;
        const mode = Theme.railGreetingMode || "auto";
        const custom = (Theme.railGreetingCustom || "").trim();
        if (mode === "custom" && custom.length > 0) {
            return custom;
        }
        if (mode === "both" && custom.length > 0) {
            return `${base}  ·  ${custom}`;
        }
        return base;
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            rail.hourText = Qt.formatDateTime(now, "HH");
            rail.minText = Qt.formatDateTime(now, "mm");
            rail.currentHour = now.getHours();
        }
    }

    // Inner viewport hairline (stops 60px from bottom bezel so PowerCornerButton curve connects cleanly)
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 18
        anchors.bottomMargin: 60
        width: 1
        color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 58
        spacing: 10

        // Top: Workspace Overview Trigger
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 11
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

        // Vertical Workspace Capsule Stack (1..6)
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

        // Center Zone: Rotated Dynamic Time Greeting & Customizable Quote
        Item {
            id: greetingSlot
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                id: railGreetingLbl
                visible: Theme.showGreeting
                anchors.centerIn: parent
                width: Math.max(40, greetingSlot.height - 20)
                horizontalAlignment: Text.AlignHCenter
                rotation: -90
                text: rail.greetingBannerText
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                font.letterSpacing: 1.1
                color: railGreetMa.containsMouse ? Theme.primary : Theme.fgOnSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            MouseArea {
                id: railGreetMa
                anchors.fill: parent
                visible: Theme.showGreeting
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.openSettingsHub("shell")
            }
        }

        // Bottom Stack: System Tray + Stacked Vertical Clock (above PowerCornerButton)
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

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
        }
    }

    // Floating Hover Preview Pill for long quotes / quick customize cue
    PopupWindow {
        visible: Theme.showGreeting && railGreetMa.containsMouse
        anchor.item: greetingSlot
        anchor.edges: Edges.Right | Edges.VCenter
        anchor.gravity: Edges.Right | Edges.VCenter
        implicitWidth: greetTipTxt.implicitWidth + 24
        implicitHeight: 32
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPill
            color: Theme.colorWithAlpha(Theme.inverseSurface, 0.94)
            Text {
                id: greetTipTxt
                anchors.centerIn: parent
                text: `${rail.greetingBannerText}  ·  Click to edit`
                font.family: Theme.fontUi
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.fgOnInverseSurface
            }
        }
    }
}
