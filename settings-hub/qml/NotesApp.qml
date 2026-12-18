import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "components"

ApplicationWindow {
    id: notesWin

    visible: true
    width: 920
    height: 620
    minimumWidth: 720
    minimumHeight: 480
    title: activeNoteTitle !== "" ? `${activeNoteTitle} · Yohaku Notes` : "Yohaku Notes"
    color: pal.background || "#100C22"

    readonly property var pal: hub.palette
    property var notesList: []
    property string searchQuery: ""
    property string activeNoteId: ""
    property string activeNoteTitle: ""
    property bool activeNotePinned: false
    property bool dirty: false
    property string saveBanner: "Saved"
    property bool loadingNote: false

    readonly property var filteredNotes: {
        const q = searchQuery.trim().toLowerCase();
        if (!q) return notesList;
        const out = [];
        for (let i = 0; i < notesList.length; ++i) {
            const it = notesList[i];
            if ((it.title || "").toLowerCase().includes(q)
                || (it.snippet || "").toLowerCase().includes(q)) {
                out.push(it);
            }
        }
        return out;
    }

    function refreshList(selectId: string): void {
        notesList = hub.listNotes() || [];
        if (selectId && selectId.length > 0) {
            openNote(selectId);
            return;
        }
        if (activeNoteId === "" && notesList.length > 0) {
            openNote(notesList[0].id);
        }
    }

    function openNote(noteId: string): void {
        if (!noteId) return;
        flushSave();
        loadingNote = true;
        const loaded = hub.loadNote(noteId);
        activeNoteId = loaded.id || noteId;
        activeNoteTitle = loaded.title || "Untitled Note";
        activeNotePinned = loaded.pinned === true;
        titleField.text = activeNoteTitle;
        bodyEditor.text = loaded.content || "";
        dirty = false;
        saveBanner = "Saved";
        loadingNote = false;
    }

    function createNewNote(): void {
        flushSave();
        const createdId = hub.saveNote("", "Untitled Note", "", false);
        refreshList(createdId);
        titleField.forceActiveFocus();
        titleField.selectAll();
    }

    function flushSave(): void {
        if (!dirty || activeNoteId === "") return;
        saveDebounce.stop();
        const cleanTitle = titleField.text.trim() || "Untitled Note";
        const savedId = hub.saveNote(activeNoteId, cleanTitle, bodyEditor.text, activeNotePinned);
        if (savedId !== "") {
            activeNoteId = savedId;
            activeNoteTitle = cleanTitle;
            dirty = false;
            saveBanner = "Saved";
            notesList = hub.listNotes() || [];
        }
    }

    function togglePinActive(): void {
        if (activeNoteId === "") return;
        activeNotePinned = !activeNotePinned;
        dirty = true;
        flushSave();
    }

    function deleteActiveNote(): void {
        if (activeNoteId === "") return;
        const victim = activeNoteId;
        activeNoteId = "";
        dirty = false;
        hub.deleteNote(victim);
        notesList = hub.listNotes() || [];
        if (notesList.length > 0) {
            openNote(notesList[0].id);
        } else {
            createNewNote();
        }
    }

    function prependMarkdown(prefix: string): void {
        const txt = bodyEditor.text || "";
        const pos = Math.max(0, Math.min(txt.length, bodyEditor.cursorPosition));
        const lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1;
        bodyEditor.text = txt.slice(0, lineStart) + prefix + txt.slice(lineStart);
        bodyEditor.cursorPosition = pos + prefix.length;
        bodyEditor.forceActiveFocus();
    }

    function wordCountOf(str: string): int {
        const trimmed = (str || "").trim();
        if (!trimmed) return 0;
        return trimmed.split(/\s+/).length;
    }

    Timer {
        id: saveDebounce
        interval: 450
        repeat: false
        onTriggered: notesWin.flushSave()
    }

    Shortcut {
        sequence: "Ctrl+N"
        onActivated: notesWin.createNewNote()
    }

    Shortcut {
        sequence: "Ctrl+S"
        onActivated: notesWin.flushSave()
    }

    onClosing: notesWin.flushSave()

    Component.onCompleted: notesWin.refreshList("")

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // LEFT: Note List Sidebar
        Rectangle {
            Layout.preferredWidth: 270
            Layout.fillHeight: true
            color: pal.surfaceLow || "#171230"

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: pal.outlineVariant || "#3F3168"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Drag bar + title + New Note
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    MouseArea {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        onPressed: notesWin.startSystemMove()
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Image {
                                width: 18
                                height: 18
                                source: "qrc:/brand/icon-scenic.png"
                                fillMode: Image.PreserveAspectFit
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Notes"
                                font.family: "Ubuntu Sans"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: pal.onSurface || "#F3EEF9"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    HubChip {
                        text: "+ New"
                        active: true
                        onClicked: notesWin.createNewNote()
                    }
                }

                // Search bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 10
                    color: pal.surfaceContainer || "#211A42"
                    border.width: 1
                    border.color: searchBox.activeFocus ? (pal.primary || "#C48BFF") : (pal.outlineVariant || "#3F3168")

                    TextInput {
                        id: searchBox
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: "Sora"
                        font.pixelSize: 12
                        color: pal.onSurface || "#F3EEF9"
                        selectionColor: pal.primary || "#C48BFF"
                        onTextChanged: notesWin.searchQuery = text

                        Text {
                            visible: searchBox.text === ""
                            text: "Search notes..."
                            font: searchBox.font
                            color: pal.onSurfaceVariant || "#C9BBE3"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: notesWin.filteredNotes

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isCurrent: modelData.id === notesWin.activeNoteId
                        width: ListView.view.width
                        height: 64
                        radius: 11
                        color: isCurrent
                               ? (pal.surfaceHighest || "#30275D")
                               : (noteRowMa.containsMouse ? (pal.surfaceHigh || "#28204F") : "transparent")
                        border.width: isCurrent ? 1 : 0
                        border.color: pal.primary || "#C48BFF"

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 3

                            RowLayout {
                                width: parent.width
                                Text {
                                    Layout.fillWidth: true
                                    text: (modelData.pinned ? "★ " : "") + (modelData.title || "Untitled")
                                    font.family: "Sora"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: pal.onSurface || "#F3EEF9"
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.updatedText || ""
                                    font.family: "Sora"
                                    font.pixelSize: 10
                                    color: pal.onSurfaceVariant || "#C9BBE3"
                                }
                            }

                            Text {
                                width: parent.width
                                text: modelData.snippet || ""
                                font.family: "Sora"
                                font.pixelSize: 11
                                color: pal.onSurfaceVariant || "#C9BBE3"
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: noteRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notesWin.openNote(modelData.id)
                        }
                    }
                }

                HubChip {
                    Layout.fillWidth: true
                    text: "Open Markdown Folder"
                    active: false
                    onClicked: hub.openNotesFolder()
                }
            }
        }

        // RIGHT: Editor Pane
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Top Window Bar + Actions
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                color: pal.background || "#100C22"

                DragHandler {
                    onActiveChanged: {
                        if (active) notesWin.startSystemMove();
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 8

                    Text {
                        text: notesWin.saveBanner
                        font.family: "Sora"
                        font.pixelSize: 11
                        color: notesWin.dirty ? (pal.primary || "#C48BFF") : (pal.onSurfaceVariant || "#C9BBE3")
                    }

                    Text {
                        text: `${notesWin.wordCountOf(bodyEditor.text)} words`
                        font.family: "Red Hat Mono"
                        font.pixelSize: 11
                        color: pal.onSurfaceVariant || "#C9BBE3"
                    }

                    Item { Layout.fillWidth: true }

                    HubChip {
                        text: notesWin.activeNotePinned ? "Pinned" : "Pin"
                        active: notesWin.activeNotePinned
                        onClicked: notesWin.togglePinActive()
                    }
                    HubChip {
                        text: "Copy"
                        active: false
                        onClicked: {
                            hub.copyTextToClipboard(`# ${titleField.text}\n\n${bodyEditor.text}`);
                            notesWin.saveBanner = "Copied";
                        }
                    }
                    HubChip {
                        text: "Delete"
                        active: false
                        onClicked: notesWin.deleteActiveNote()
                    }

                    HubWindowControls {
                        targetWindow: notesWin
                        onCloseRequested: notesWin.flushSave()
                    }
                }
            }

            // Markdown quick bar
            Row {
                Layout.fillWidth: true
                Layout.leftMargin: 24
                Layout.rightMargin: 24
                Layout.bottomMargin: 8
                spacing: 6

                Repeater {
                    model: [
                        { label: "H1", prefix: "# " },
                        { label: "H2", prefix: "## " },
                        { label: "List", prefix: "- " },
                        { label: "Todo", prefix: "- [ ] " },
                        { label: "Quote", prefix: "> " },
                        { label: "Code", prefix: "```\n" }
                    ]
                    delegate: HubChip {
                        required property var modelData
                        text: modelData.label
                        active: false
                        onClicked: notesWin.prependMarkdown(modelData.prefix)
                    }
                }
            }

            // Note Title Input
            TextField {
                id: titleField
                Layout.fillWidth: true
                Layout.leftMargin: 24
                Layout.rightMargin: 24
                font.family: "Ubuntu Sans"
                font.pixelSize: 22
                font.weight: Font.Bold
                color: pal.onSurface || "#F3EEF9"
                placeholderText: "Note title..."
                placeholderTextColor: pal.onSurfaceVariant || "#C9BBE3"
                background: Rectangle {
                    color: "transparent"
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: pal.outlineVariant || "#3F3168"
                    }
                }
                onTextChanged: {
                    if (!notesWin.loadingNote) {
                        notesWin.dirty = true;
                        notesWin.saveBanner = "Editing...";
                        saveDebounce.restart();
                    }
                }
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                clip: true

                TextArea {
                    id: bodyEditor
                    width: parent.width
                    wrapMode: TextEdit.Wrap
                    font.family: "Sora"
                    font.pixelSize: 13
                    color: pal.onSurface || "#F3EEF9"
                    selectionColor: pal.primary || "#C48BFF"
                    placeholderText: "Write in Markdown..."
                    placeholderTextColor: pal.onSurfaceVariant || "#C9BBE3"
                    background: null
                    onTextChanged: {
                        if (!notesWin.loadingNote) {
                            notesWin.dirty = true;
                            notesWin.saveBanner = "Editing...";
                            saveDebounce.restart();
                        }
                    }
                }
            }
        }
    }
}
