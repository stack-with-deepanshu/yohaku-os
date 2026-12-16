import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Polkit
import "../services"
import "widgets"

Scope {
    id: root

    PolkitAgent {
        id: polkitAgent
    }

    FloatingWindow {
        title: "YohakuOS Authentication"
        visible: polkitAgent.isActive
        implicitWidth: 420
        implicitHeight: 270
        color: Theme.surfaceLowest

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                YohakuGlyph { icon: "admin_panel_settings"; size: 24; color: Theme.primary }
                Text {
                    Layout.fillWidth: true
                    text: "Authentication Required"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 18
                    font.weight: Font.SemiBold
                    color: Theme.fgOnSurface
                }
            }

            Text {
                Layout.fillWidth: true
                text: polkitAgent.flow ? (polkitAgent.flow.message || "") : ""
                font.family: Theme.fontUi
                font.pixelSize: 13
                color: Theme.fgOnSurface
                wrapMode: Text.WordWrap
            }

            Text {
                visible: polkitAgent.flow && polkitAgent.flow.failed
                text: "Authentication failed, please try again."
                font.family: Theme.fontUi
                font.pixelSize: 12
                color: Theme.error
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: Theme.radiusPill
                color: Theme.surfaceLow
                border.width: authInput.activeFocus ? 2 : 1
                border.color: authInput.activeFocus ? Theme.primary : Theme.outlineVariant

                TextInput {
                    id: authInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: (polkitAgent.flow && polkitAgent.flow.responseVisible) ? TextInput.Normal : TextInput.Password
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    color: Theme.fgOnSurface
                    onAccepted: {
                        if (polkitAgent.flow) {
                            polkitAgent.flow.submit(text);
                            text = "";
                        }
                    }

                    Text {
                        visible: authInput.text.length === 0
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: polkitAgent.flow ? (polkitAgent.flow.inputPrompt || "Password") : "Password"
                        font: authInput.font
                        color: Theme.fgOnSurfaceVariant
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                YohakuChip {
                    text: "Cancel"
                    backgroundColor: Theme.surfaceHigh
                    foregroundColor: Theme.fgOnSurface
                    onClicked: {
                        if (polkitAgent.flow) polkitAgent.flow.cancelAuthenticationRequest();
                        authInput.text = "";
                    }
                }
                YohakuChip {
                    text: "Authenticate"
                    active: true
                    onClicked: {
                        if (polkitAgent.flow) {
                            polkitAgent.flow.submit(authInput.text);
                            authInput.text = "";
                        }
                    }
                }
            }
        }
    }
}
