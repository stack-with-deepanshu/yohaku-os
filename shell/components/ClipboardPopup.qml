import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"
import "widgets"

PanelWindow {
    id: clipPopup

    required property var screen
    visible: ShellState.clipboardOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-clipboard"
    WlrLayershell.keyboardFocus: ShellState.clipboardOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.barHeight + Theme.borderWidth + 10
        right: Theme.borderWidth + 14
    }
    implicitWidth: 380
    implicitHeight: Math.min(540, Math.max(240, clipList.count * 62 + 128))

    property var historyItems: []
    property string searchQuery: ""

    readonly property var filteredItems: {
        const q = searchQuery.trim().toLowerCase();
        if (!q) return historyItems;
        const out = [];
        for (let i = 0; i < historyItems.length; ++i) {
            const it = historyItems[i];
            if ((it.preview || "").toLowerCase().includes(q)) {
                out.push(it);
            }
        }
        return out;
    }

    readonly property string syncAndListScript:
        "import hashlib, json, os, shutil, subprocess\n" +
        "data_home = os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share')\n" +
        "hist_dir = os.path.join(data_home, 'yohaku')\n" +
        "hist_path = os.path.join(hist_dir, 'clipboard-history.json')\n" +
        "os.makedirs(hist_dir, exist_ok=True)\n" +
        "try:\n" +
        "  with open(hist_path, 'r', encoding='utf-8') as f: items = json.load(f)\n" +
        "  if not isinstance(items, list): items = []\n" +
        "except Exception:\n" +
        "  items = []\n" +
        "wl_paste = shutil.which('wl-paste')\n" +
        "if wl_paste:\n" +
        "  r = subprocess.run([wl_paste, '--no-newline'], capture_output=True, text=True, check=False)\n" +
        "  cur = r.stdout if r.returncode == 0 else ''\n" +
        "  if cur and cur.strip():\n" +
        "    h = hashlib.sha256(cur.encode('utf-8')).hexdigest()[:16]\n" +
        "    pinned_map = {it.get('id'): bool(it.get('pinned')) for it in items if isinstance(it, dict)}\n" +
        "    items = [it for it in items if isinstance(it, dict) and it.get('id') != h]\n" +
        "    items.insert(0, {'id': h, 'text': cur[:8192], 'preview': ' '.join(cur.split())[:140], 'pinned': pinned_map.get(h, False), 'source': 'local'})\n" +
        "items = items[:50]\n" +
        "with open(hist_path, 'w', encoding='utf-8') as f: json.dump(items, f, ensure_ascii=False)\n" +
        "merged = sorted(items, key=lambda x: not bool(x.get('pinned', False)))\n" +
        "seen = set(it.get('preview', '') for it in merged)\n" +
        "ch = shutil.which('cliphist')\n" +
        "if ch:\n" +
        "  rc = subprocess.run([ch, 'list'], capture_output=True, text=True, check=False)\n" +
        "  if rc.returncode == 0:\n" +
        "    for ln in rc.stdout.splitlines()[:40]:\n" +
        "      parts = ln.split('\\t', 1)\n" +
        "      if len(parts) == 2:\n" +
        "        cid, prev = parts[0].strip(), parts[1].strip()\n" +
        "        if prev and prev not in seen and not prev.startswith('[[ binary data'):\n" +
        "          seen.add(prev)\n" +
        "          merged.append({'id': cid, 'text': prev, 'preview': prev[:140], 'pinned': False, 'source': 'cliphist'})\n" +
        "print(json.dumps(merged[:60]))\n"

    function refreshHistory(): void {
        if (!histProc.running) {
            histProc.running = true;
        }
    }

    function pasteHistoryItem(item: var): void {
        if (!item) return;
        const script =
            "import shutil, subprocess, sys\n" +
            "src, cid, txt = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "wc = shutil.which('wl-copy')\n" +
            "ch = shutil.which('cliphist')\n" +
            "if src == 'cliphist' and ch and wc:\n" +
            "  dec = subprocess.run([ch, 'decode', cid], capture_output=True, check=False)\n" +
            "  if dec.returncode == 0:\n" +
            "    subprocess.run([wc], input=dec.stdout, check=False)\n" +
            "    sys.exit(0)\n" +
            "if wc:\n" +
            "  subprocess.run([wc], input=txt.encode('utf-8'), check=False)\n";
        Quickshell.execDetached(["python3", "-c", script, item.source || "local", String(item.id || ""), String(item.text || "")]);
        ShellState.clipboardOpen = false;
        ShellState.showOsd("content_paste", "Copied to Clipboard", 1.0, false);
    }

    function mutateItem(op: string, itemId: string): void {
        const script =
            "import json, os, shutil, subprocess, sys\n" +
            "op, tid = sys.argv[1], sys.argv[2]\n" +
            "data_home = os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share')\n" +
            "hist_path = os.path.join(data_home, 'yohaku', 'clipboard-history.json')\n" +
            "try:\n" +
            "  with open(hist_path, 'r', encoding='utf-8') as f: items = json.load(f)\n" +
            "except Exception:\n" +
            "  items = []\n" +
            "if op == 'clear':\n" +
            "  items = [it for it in items if isinstance(it, dict) and it.get('pinned')]\n" +
            "  ch = shutil.which('cliphist')\n" +
            "  if ch: subprocess.run([ch, 'wipe'], check=False)\n" +
            "elif op == 'delete':\n" +
            "  items = [it for it in items if isinstance(it, dict) and it.get('id') != tid]\n" +
            "elif op == 'pin':\n" +
            "  for it in items:\n" +
            "    if isinstance(it, dict) and it.get('id') == tid:\n" +
            "      it['pinned'] = not bool(it.get('pinned', False))\n" +
            "with open(hist_path, 'w', encoding='utf-8') as f: json.dump(items, f, ensure_ascii=False)\n";
        actionProc.command = ["python3", "-c", script, op, itemId || ""];
        actionProc.running = true;
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            clipSearch.text = "";
            refreshHistory();
            clipSearch.forceActiveFocus();
        }
    }

    // Quiet background clipboard poll while awake so local history captures even without cliphist
    Timer {
        interval: 4000
        repeat: true
        running: !ShellState.locked
        triggeredOnStart: true
        onTriggered: clipPopup.refreshHistory()
    }

    Process {
        id: histProc
        command: ["python3", "-c", clipPopup.syncAndListScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        clipPopup.historyItems = parsed;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        onExited: clipPopup.refreshHistory()
    }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Theme.colorWithAlpha(Theme.surfaceLow, 0.96)
        border.width: 1
        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.65)
        clip: true

        Keys.onEscapePressed: ShellState.clipboardOpen = false

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                YohakuGlyph { icon: "content_paste"; size: 17; color: Theme.primary }
                Text {
                    Layout.fillWidth: true
                    text: "Global Clipboard"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: Theme.fgOnSurface
                }

                YohakuChip {
                    text: "Clear"
                    onClicked: clipPopup.mutateItem("clear", "")
                }
            }

            // Search Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 10
                color: Theme.surfaceContainer
                border.width: 1
                border.color: clipSearch.activeFocus ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.45)

                TextInput {
                    id: clipSearch
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontUi
                    font.pixelSize: 12
                    color: Theme.fgOnSurface
                    selectionColor: Theme.primary
                    onTextChanged: clipPopup.searchQuery = text
                    Keys.onEscapePressed: ShellState.clipboardOpen = false
                    Keys.onReturnPressed: {
                        if (clipPopup.filteredItems.length > 0) {
                            clipPopup.pasteHistoryItem(clipPopup.filteredItems[0]);
                        }
                    }

                    Text {
                        visible: clipSearch.text === ""
                        text: "Search clipboard history (Super+V)..."
                        font: clipSearch.font
                        color: Theme.fgOnSurfaceVariant
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Entries
            ListView {
                id: clipList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: clipPopup.filteredItems

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 54
                    radius: 11
                    color: rowMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                    border.width: modelData.pinned ? 1 : 0
                    border.color: Theme.colorWithAlpha(Theme.primary, 0.55)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8

                        MouseArea {
                            id: rowMa
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: clipPopup.pasteHistoryItem(modelData)

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: modelData.preview || ""
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    color: Theme.fgOnSurface
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: (modelData.pinned ? "Pinned · " : "") + (modelData.source === "cliphist" ? "cliphist" : "Saved")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: modelData.pinned ? Theme.primary : Theme.fgOnSurfaceVariant
                                }
                            }
                        }

                        Rectangle {
                            visible: modelData.source !== "cliphist"
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 7
                            color: pinMa.containsMouse ? Theme.surfaceHighest : "transparent"
                            YohakuGlyph {
                                anchors.centerIn: parent
                                icon: "keep"
                                size: 13
                                color: modelData.pinned ? Theme.primary : Theme.fgOnSurfaceVariant
                            }
                            MouseArea {
                                id: pinMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clipPopup.mutateItem("pin", modelData.id || "")
                            }
                        }

                        Rectangle {
                            visible: modelData.source !== "cliphist"
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 7
                            color: delMa.containsMouse ? Theme.colorWithAlpha(Theme.error, 0.20) : "transparent"
                            YohakuGlyph {
                                anchors.centerIn: parent
                                icon: "close"
                                size: 13
                                color: delMa.containsMouse ? Theme.error : Theme.fgOnSurfaceVariant
                            }
                            MouseArea {
                                id: delMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clipPopup.mutateItem("delete", modelData.id || "")
                            }
                        }
                    }
                }
            }

            Text {
                visible: clipPopup.filteredItems.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "Clipboard history is empty — copy any text to capture."
                font.family: Theme.fontUi
                font.pixelSize: 11
                color: Theme.fgOnSurfaceVariant
            }
        }
    }
}
