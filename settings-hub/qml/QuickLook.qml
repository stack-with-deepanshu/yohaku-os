import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"

ApplicationWindow {
    id: qlWin

    visible: true
    width: 820
    height: 600
    minimumWidth: 520
    minimumHeight: 400
    title: meta.fileName ? `${meta.fileName} · Quick Look` : "Quick Look"
    color: "transparent"

    readonly property var pal: hub.palette
    property var meta: ({})
    property int pdfPageIndex: 0
    property bool fitImage: true

    function loadCurrentTarget(): void {
        pdfPageIndex = 0;
        fitImage = true;
        meta = hub.inspectFileForPreview(hub.previewPath || "") || ({});
    }

    Connections {
        target: hub
        function onPreviewPathChanged() {
            qlWin.loadCurrentTarget();
        }
    }

    onClosing: hub.stopPreviewAudio()

    Component.onCompleted: loadCurrentTarget()

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: pal.background || "#100C22"
        border.width: 1
        border.color: pal.outlineVariant || "#3F3168"
        clip: true

        focus: true
        Keys.onEscapePressed: qlWin.close()
        Keys.onSpacePressed: qlWin.close()
        Keys.onReturnPressed: {
            if (meta.path) {
                hub.openPathWithDefault(meta.path);
                qlWin.close();
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header bar with file name, metadata pill, quick actions, and traffic lights
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                color: pal.surfaceLow || "#171230"

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: pal.outlineVariant || "#3F3168"
                }

                DragHandler {
                    onActiveChanged: {
                        if (active) qlWin.startSystemMove();
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: meta.fileName || "Quick Look"
                        font.family: "Ubuntu Sans"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: pal.onSurface || "#F3EEF9"
                        elide: Text.ElideMiddle
                    }

                    Text {
                        text: meta.sizeText ? `${meta.sizeText} · ${meta.mimeType || ""}` : ""
                        font.family: "Red Hat Mono"
                        font.pixelSize: 10
                        color: pal.onSurfaceVariant || "#C9BBE3"
                    }

                    HubChip {
                        visible: meta.kind === "image"
                        text: qlWin.fitImage ? "1:1 Zoom" : "Fit"
                        active: !qlWin.fitImage
                        onClicked: qlWin.fitImage = !qlWin.fitImage
                    }

                    HubChip {
                        visible: meta.kind === "text" || meta.kind === "archive"
                        text: "Copy"
                        active: false
                        onClicked: hub.copyTextToClipboard(meta.textContent || "")
                    }

                    HubChip {
                        text: "Files"
                        active: false
                        onClicked: {
                            if (meta.path) hub.revealInFiles(meta.path);
                        }
                    }

                    HubChip {
                        text: "Open"
                        active: true
                        onClicked: {
                            if (meta.path) {
                                hub.openPathWithDefault(meta.path);
                                qlWin.close();
                            }
                        }
                    }

                    HubWindowControls {
                        targetWindow: qlWin
                        showMinimize: false
                    }
                }
            }

            // Preview Body
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // 1. IMAGE PREVIEW
                ScrollView {
                    visible: meta.kind === "image"
                    anchors.fill: parent
                    anchors.margins: 14
                    clip: true

                    Item {
                        width: Math.max(parent.width, imgView.width)
                        height: Math.max(parent.height, imgView.height)

                        AnimatedImage {
                            id: animView
                            visible: meta.isAnimated === true && meta.previewUrl !== ""
                            anchors.centerIn: parent
                            width: qlWin.fitImage ? Math.min(parent.width, implicitWidth || parent.width) : implicitWidth
                            height: qlWin.fitImage ? Math.min(parent.height, implicitHeight || parent.height) : implicitHeight
                            fillMode: Image.PreserveAspectFit
                            source: (meta.isAnimated === true && meta.previewUrl) ? meta.previewUrl : ""
                        }

                        Image {
                            id: imgView
                            visible: meta.isAnimated !== true && meta.previewUrl !== ""
                            anchors.centerIn: parent
                            width: qlWin.fitImage ? parent.width : Math.max(100, sourceSize.width)
                            height: qlWin.fitImage ? parent.height : Math.max(100, sourceSize.height)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            sourceSize: qlWin.fitImage ? Qt.size(1600, 1200) : Qt.size(0, 0)
                            source: (meta.kind === "image" && meta.isAnimated !== true && meta.previewUrl) ? meta.previewUrl : ""
                        }
                    }
                }

                // 2. PDF PREVIEW (rendered PNG pages or extracted text fallback)
                ColumnLayout {
                    visible: meta.kind === "pdf"
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    RowLayout {
                        visible: meta.pdfPages && meta.pdfPages.length > 0
                        Layout.fillWidth: true
                        HubChip {
                            text: "Prev Page"
                            active: qlWin.pdfPageIndex > 0
                            onClicked: {
                                if (qlWin.pdfPageIndex > 0) qlWin.pdfPageIndex -= 1;
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: meta.pdfPages ? `Page ${qlWin.pdfPageIndex + 1} of ${meta.pdfPages.length}` : ""
                            font.family: "Sora"
                            font.pixelSize: 12
                            color: pal.onSurfaceVariant || "#C9BBE3"
                        }
                        HubChip {
                            text: "Next Page"
                            active: meta.pdfPages && (qlWin.pdfPageIndex + 1 < meta.pdfPages.length)
                            onClicked: {
                                if (meta.pdfPages && qlWin.pdfPageIndex + 1 < meta.pdfPages.length) {
                                    qlWin.pdfPageIndex += 1;
                                }
                            }
                        }
                    }

                    Image {
                        visible: meta.pdfPages && meta.pdfPages.length > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        source: (meta.pdfPages && meta.pdfPages.length > qlWin.pdfPageIndex)
                                ? meta.pdfPages[qlWin.pdfPageIndex] : ""
                    }

                    ScrollView {
                        visible: (!meta.pdfPages || meta.pdfPages.length === 0)
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        TextArea {
                            readOnly: true
                            wrapMode: TextEdit.Wrap
                            font.family: "Sora"
                            font.pixelSize: 12
                            color: pal.onSurface || "#F3EEF9"
                            text: (meta.textContent && meta.textContent.length > 0)
                                  ? meta.textContent
                                  : "PDF renderer unavailable here — click Open to view in Document Viewer."
                            background: null
                        }
                    }
                }

                // 3. TEXT / CODE / ARCHIVE PREVIEW
                ScrollView {
                    visible: meta.kind === "text" || meta.kind === "archive"
                    anchors.fill: parent
                    anchors.margins: 14
                    clip: true

                    TextArea {
                        readOnly: true
                        wrapMode: TextEdit.Wrap
                        font.family: "Red Hat Mono"
                        font.pixelSize: 12
                        color: pal.onSurface || "#F3EEF9"
                        selectionColor: pal.primary || "#C48BFF"
                        text: (meta.textContent || "")
                              + (meta.truncated ? "\n\n--- Truncated at 256 KB preview limit ---" : "")
                        background: null
                    }
                }

                // 4. DIRECTORY LISTING
                ListView {
                    visible: meta.kind === "directory"
                    anchors.fill: parent
                    anchors.margins: 14
                    clip: true
                    spacing: 4
                    model: meta.entries || []

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 36
                        radius: 9
                        color: dirRowMa.containsMouse ? (pal.surfaceContainer || "#211A42") : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            Text {
                                text: modelData.isDir ? "DIR" : "FILE"
                                font.family: "Red Hat Mono"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: modelData.isDir ? (pal.primary || "#C48BFF") : (pal.onSurfaceVariant || "#C9BBE3")
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                font.family: "Sora"
                                font.pixelSize: 12
                                color: pal.onSurface || "#F3EEF9"
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.sizeText || ""
                                font.family: "Red Hat Mono"
                                font.pixelSize: 11
                                color: pal.onSurfaceVariant || "#C9BBE3"
                            }
                        }

                        MouseArea {
                            id: dirRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hub.setPreviewPath(modelData.path)
                        }
                    }
                }

                // 5. AUDIO / VIDEO / GENERIC BINARY METADATA
                ColumnLayout {
                    visible: meta.kind === "audio" || meta.kind === "video" || meta.kind === "binary" || !meta.exists
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 64, 520)
                    spacing: 14

                    Image {
                        visible: meta.kind === "video" && meta.previewUrl !== ""
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 440
                        Layout.preferredHeight: 260
                        fillMode: Image.PreserveAspectFit
                        cache: false
                        source: (meta.kind === "video" && meta.previewUrl) ? meta.previewUrl : ""
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: infoCol.implicitHeight + 28
                        radius: 14
                        color: pal.surfaceLow || "#171230"
                        border.width: 1
                        border.color: pal.outlineVariant || "#3F3168"

                        Column {
                            id: infoCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 16
                            spacing: 6

                            Text {
                                width: parent.width
                                text: meta.exists ? (meta.fileName || "") : "File does not exist"
                                font.family: "Ubuntu Sans"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: pal.onSurface || "#F3EEF9"
                                elide: Text.ElideMiddle
                            }
                            Text {
                                width: parent.width
                                text: `Type: ${meta.mimeType || "unknown"}  ·  Size: ${meta.sizeText || "-"}`
                                font.family: "Sora"
                                font.pixelSize: 12
                                color: pal.onSurfaceVariant || "#C9BBE3"
                            }
                            Text {
                                width: parent.width
                                text: `Modified: ${meta.modifiedText || "-"}  ·  Permissions: ${meta.permissions || "-"}`
                                font.family: "Red Hat Mono"
                                font.pixelSize: 11
                                color: pal.onSurfaceVariant || "#C9BBE3"
                            }
                            Text {
                                visible: (meta.mediaInfo || "") !== ""
                                width: parent.width
                                text: meta.mediaInfo || ""
                                font.family: "Red Hat Mono"
                                font.pixelSize: 11
                                color: pal.primary || "#C48BFF"
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10
                        HubChip {
                            visible: meta.kind === "audio" || meta.kind === "video"
                            text: hub.previewAudioPlaying ? "Stop Preview" : "Play Audio Preview"
                            active: true
                            onClicked: hub.togglePreviewAudio(meta.path || "")
                        }
                        HubChip {
                            visible: meta.exists === true
                            text: "Copy File Path"
                            active: false
                            onClicked: hub.copyTextToClipboard(meta.path || "")
                        }
                    }
                }
            }

            // Footer hint
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                color: pal.surfaceLow || "#171230"

                Text {
                    anchors.centerIn: parent
                    text: "Space / Esc Close · Enter Open in Default App · Type-aware Quick Look"
                    font.family: "Sora"
                    font.pixelSize: 10
                    color: pal.onSurfaceVariant || "#C9BBE3"
                }
            }
        }
    }
}
