import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"

// Wayland ScreenCast Portal Output Picker (`yohaku-screencast-picker` / `chooser_type=dmenu`).
// Receives candidate outputs from xdg-desktop-portal-wlr via stdin, displays display cards,
// and emits the selected output name to stdout cleanly.
ApplicationWindow {
    id: picker

    visible: true
    width: 520
    height: 440
    minimumWidth: 440
    minimumHeight: 360
    title: "Share Your Screen"
    color: "transparent"

    readonly property var pal: hub.palette
    property string selectedOutput: (hub.pickerCandidates && hub.pickerCandidates.length > 0) ? hub.pickerCandidates[0] : ""

    onClosing: hub.cancelScreenCastPicker()

    function displayMetaFor(outName: string): var {
        const list = hub.displays || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i].name === outName) return list[i];
        }
        return null;
    }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: picker.pal.background || "#100C22"
        border.width: 1
        border.color: picker.pal.outlineVariant || "#3F3168"
        clip: true

        focus: true
        Keys.onEscapePressed: hub.cancelScreenCastPicker()
        Keys.onReturnPressed: {
            if (picker.selectedOutput !== "") {
                hub.selectScreenCastOutput(picker.selectedOutput);
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                color: picker.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: picker.pal.outlineVariant || "#3F3168"
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: picker.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 16
                    spacing: 10

                    Image {
                        Layout.preferredWidth: 24; Layout.preferredHeight: 14
                        source: "qrc:/brand/emblem.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        text: "Share Screen · Wayland Portal"
                        font.family: "Ubuntu Sans"; font.pixelSize: 15; font.weight: Font.DemiBold
                        color: picker.pal.onSurface || "#F3EEF9"
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 18; height: 18; radius: 9
                        color: clsMa.containsMouse ? "#FB7185" : "#F43F5E"
                        Text { anchors.centerIn: parent; text: "×"; font.family: "Sora"; font.pixelSize: 12; font.weight: Font.Bold; color: "#FFFFFF" }
                        MouseArea {
                            id: clsMa; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hub.cancelScreenCastPicker()
                        }
                    }
                }
            }

            // Candidate Monitor List
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: "Select which display to share with the requesting application:"
                    font.family: "Sora"; font.pixelSize: 12
                    color: picker.pal.onSurfaceVariant || "#C9BBE3"
                    wrapMode: Text.WordWrap
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 10

                        Repeater {
                            model: hub.pickerCandidates
                            delegate: Rectangle {
                                id: outCard
                                required property string modelData
                                readonly property var meta: picker.displayMetaFor(modelData)
                                readonly property bool selected: picker.selectedOutput === modelData

                                Layout.fillWidth: true
                                implicitHeight: outCol.implicitHeight + 22
                                radius: 14
                                color: selected ? (picker.pal.surfaceContainer || "#211A42") : (picker.pal.surfaceLow || "#171230")
                                border.width: selected ? 2 : 1
                                border.color: selected ? (picker.pal.primary || "#C48BFF") : (picker.pal.outlineVariant || "#3F3168")

                                RowLayout {
                                    id: outCol
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.margins: 14
                                    spacing: 14

                                    Rectangle {
                                        width: 52; height: 38; radius: 8
                                        color: picker.pal.background || "#100C22"
                                        border.width: 2
                                        border.color: outCard.selected ? (picker.pal.primary || "#C48BFF") : (picker.pal.outlineVariant || "#3F3168")
                                        Text {
                                            anchors.centerIn: parent
                                            text: "🖥"
                                            font.pixelSize: 16
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            text: outCard.modelData + (outCard.meta && outCard.meta.description ? (" · " + outCard.meta.description) : "")
                                            font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: picker.pal.onSurface || "#F3EEF9"
                                            elide: Text.ElideRight; width: parent.width
                                        }
                                        Text {
                                            text: outCard.meta
                                                  ? `${outCard.meta.resolution || "Active Output"}  ·  Pos (${outCard.meta.posX || 0}, ${outCard.meta.posY || 0})  ·  Scale ${outCard.meta.scale || 1.0}x`
                                                  : "Wayland Output"
                                            font.family: "Red Hat Mono"; font.pixelSize: 11
                                            color: picker.pal.onSurfaceVariant || "#C9BBE3"
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: picker.selectedOutput = outCard.modelData
                                    onDoubleClicked: hub.selectScreenCastOutput(outCard.modelData)
                                }
                            }
                        }
                    }
                }
            }

            // Bottom Action Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: picker.pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 1; color: picker.pal.outlineVariant || "#3F3168"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18; anchors.rightMargin: 18
                    spacing: 10

                    HubChip {
                        text: "Cancel"
                        onClicked: hub.cancelScreenCastPicker()
                    }
                    Item { Layout.fillWidth: true }
                    HubChip {
                        text: picker.selectedOutput !== "" ? ("Share " + picker.selectedOutput) : "Share Screen"
                        active: picker.selectedOutput !== ""
                        onClicked: {
                            if (picker.selectedOutput !== "") {
                                hub.selectScreenCastOutput(picker.selectedOutput);
                            }
                        }
                    }
                }
            }
        }
    }
}
