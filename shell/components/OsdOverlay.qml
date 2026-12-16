import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

PanelWindow {
    id: osd

    required property var modelData
    screen: modelData
    visible: ShellState.osdVisible

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }
    margins {
        bottom: 98
    }

    implicitWidth: 280
    implicitHeight: 54
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusPill
        color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.96)
        border.width: 1
        border.color: Theme.outlineVariant

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            spacing: 12

            YohakuGlyph {
                icon: ShellState.osdIcon
                size: 20
                color: Theme.primary
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: ShellState.osdLabel
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.fgOnSurface
                    }
                    Text {
                        visible: ShellState.osdHasProgress
                        text: `${Math.round(ShellState.osdValue * 100)}%`
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.primary
                    }
                }

                Rectangle {
                    visible: ShellState.osdHasProgress
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.surfaceHighest

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * ShellState.osdValue
                        radius: 3
                        color: Theme.primary
                    }
                }
            }
        }
    }
}
