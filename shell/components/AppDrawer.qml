import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../services"
import "../services/SmartSearch.js" as SmartSearch
import "widgets"

// macOS Launchpad-inspired frosted glass App Launcher.
// Translucent overlay triggers SceneFX Kawase blur across live windows & wallpaper underneath.
PanelWindow {
    id: drawer

    required property var modelData
    screen: modelData
    visible: ShellState.drawerOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-drawer"
    WlrLayershell.keyboardFocus: ShellState.drawerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins {
        top: 36
        bottom: 8
        left: Theme.leftRailWidth
        right: 8
    }

    color: "transparent"

    property string searchQuery: ""
    property string activeCategory: "All"
    property var fileMatches: []

    function triggerFileSearch(): void {
        const q = searchQuery.trim();
        if (q.length === 0 || q.startsWith("=") || q.startsWith(">") || q.startsWith("!") || q.startsWith("?") || q.startsWith("@")) {
            fileMatches = [];
            return;
        }
        if (q.startsWith("/") || q.startsWith("~") || q.length >= 3) {
            if (fileSearchProc.running) {
                fileSearchProc.running = false;
            }
            fileSearchProc.running = true;
        } else {
            fileMatches = [];
        }
    }

    function executeSmartAction(item): void {
        if (!item) return;
        if (item.kind === "calc") {
            Quickshell.execDetached(["sh", "-c", "command -v wl-copy >/dev/null 2>&1 && printf '%s' \"$1\" | wl-copy || true", "sh", item.value]);
            ShellState.showOsd("calculate", "Copied " + item.value, 1.0, false);
            ShellState.drawerOpen = false;
        } else if (item.kind === "window" && item.toplevel) {
            item.toplevel.activate();
            ShellState.drawerOpen = false;
        } else if (item.kind === "term") {
            Quickshell.execDetached(["foot", "-e", "bash", "-lc", item.command + "; echo ''; read -n 1 -s -r -p 'Press any key to close...'"]);
            ShellState.drawerOpen = false;
        } else if (item.kind === "exec") {
            Quickshell.execDetached(["bash", "-lc", item.command]);
            ShellState.drawerOpen = false;
        } else if (item.kind === "web") {
            Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(item.query)]);
            ShellState.drawerOpen = false;
        } else if (item.kind === "file") {
            Quickshell.execDetached(["xdg-open", item.path]);
            ShellState.drawerOpen = false;
        }
    }

    Timer {
        id: fileDebounce
        interval: 160
        repeat: false
        onTriggered: drawer.triggerFileSearch()
    }

    Process {
        id: fileSearchProc
        command: [
            "bash", "-c",
            "Q=\"$1\"; HOME_DIR=\"${HOME}\"; " +
            "case \"$Q\" in '~') Q=\"$HOME_DIR\";; '~/'*) Q=\"$HOME_DIR/${Q#~/}\";; esac; " +
            "if [[ \"$Q\" == /* ]]; then " +
            "  DIR=$(dirname \"$Q\"); BASE=$(basename \"$Q\"); [ -d \"$Q\" ] && { DIR=\"$Q\"; BASE=\"\"; }; " +
            "  [ -d \"$DIR\" ] && find \"$DIR\" -maxdepth 2 -iname \"*${BASE}*\" 2>/dev/null | head -n 6 | while IFS= read -r P; do [ -d \"$P\" ] && T=DIR || T=FILE; printf '%s\\t%s\\n' \"$T\" \"$P\"; done; " +
            "else " +
            "  find \"$HOME_DIR\" -maxdepth 3 \\( -name '.*' -o -name node_modules -o -name target -o -name build \\) -prune -o -iname \"*${Q}*\" -print 2>/dev/null | head -n 6 | while IFS= read -r P; do [ -d \"$P\" ] && T=DIR || T=FILE; printf '%s\\t%s\\n' \"$T\" \"$P\"; done; " +
            "fi",
            "bash", drawer.searchQuery.trim()
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const out = [];
                for (let i = 0; i < lines.length; ++i) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const tab = line.indexOf("\t");
                    if (tab < 0) continue;
                    const isDir = line.slice(0, tab) === "DIR";
                    const p = line.slice(tab + 1);
                    const slash = p.lastIndexOf("/");
                    const name = slash >= 0 ? p.slice(slash + 1) : p;
                    out.push({ isDir: isDir, path: p, name: name });
                }
                drawer.fileMatches = out;
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            fileMatches = [];
            searchInput.text = "";
            searchInput.forceActiveFocus();
        } else {
            fileDebounce.stop();
            searchQuery = "";
            fileMatches = [];
            searchInput.text = "";
        }
    }

    readonly property var smartActions: {
        const out = [];
        const raw = searchQuery.trim();
        if (raw.length === 0) return out;

        const mathVal = SmartSearch.evaluateMath(raw);
        if (mathVal !== null) {
            out.push({
                kind: "calc",
                icon: "calculate",
                title: "= " + mathVal,
                subtitle: "Calculator · Press Enter or click to copy",
                value: mathVal
            });
        }

        if (raw.startsWith(">") || raw.startsWith("!")) {
            const cmd = raw.slice(1).trim();
            if (cmd.length > 0) {
                out.push({
                    kind: "term",
                    icon: "terminal",
                    title: "Run in Foot Terminal: " + cmd,
                    subtitle: "Interactive shell command",
                    command: cmd
                });
                out.push({
                    kind: "exec",
                    icon: "bolt",
                    title: "Run Detached: " + cmd,
                    subtitle: "Execute command in background",
                    command: cmd
                });
            }
            return out;
        }

        if (raw.startsWith("?")) {
            const wq = raw.slice(1).trim();
            if (wq.length > 0) {
                out.push({
                    kind: "web",
                    icon: "travel_explore",
                    title: "Web Search: " + wq,
                    subtitle: "Open in default browser",
                    query: wq
                });
            }
            return out;
        }

        const winFilter = raw.startsWith("@") ? raw.slice(1).trim().toLowerCase() : raw.toLowerCase();
        if (raw.startsWith("@") || raw.length >= 2) {
            const wins = ToplevelManager.toplevels.values;
            let added = 0;
            for (let i = 0; i < wins.length && added < 4; ++i) {
                const w = wins[i];
                const aid = (w.appId || "").trim();
                const ttl = (w.title || "").trim();
                if (winFilter.length === 0 || (aid + " " + ttl).toLowerCase().includes(winFilter)) {
                    out.push({
                        kind: "window",
                        icon: "tab",
                        title: ttl || aid || "Window",
                        subtitle: "Switch to open window · " + (aid || "app"),
                        toplevel: w
                    });
                    ++added;
                }
            }
        }

        for (let j = 0; j < fileMatches.length; ++j) {
            const fm = fileMatches[j];
            out.push({
                kind: "file",
                icon: fm.isDir ? "folder" : "description",
                title: fm.name,
                subtitle: fm.path,
                path: fm.path
            });
        }
        return out;
    }

    readonly property var filteredApps: {
        const all = DesktopEntries.applications.values;
        const q = searchQuery.trim().toLowerCase();
        const cat = activeCategory;
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const app = all[i];
            if (app.noDisplay) continue;
            if (cat !== "All") {
                const cats = app.categories || [];
                const joined = cats.join(",").toLowerCase();
                if (cat === "Developer" && !joined.includes("development")) continue;
                if (cat === "Productivity" && !joined.includes("office") && !joined.includes("utility")) continue;
                if (cat === "System" && !joined.includes("system") && !joined.includes("settings")) continue;
            }
            if (q.length > 0) {
                const hay = (app.name + " " + app.genericName + " " + app.comment + " " + app.id).toLowerCase();
                if (!hay.includes(q)) continue;
            }
            out.push(app);
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: 18
        topRightRadius: 18
        bottomRightRadius: 18
        bottomLeftRadius: 28
        color: Theme.isDark
               ? Qt.rgba(0.05, 0.04, 0.11, 0.46)
               : Qt.rgba(0.96, 0.94, 0.99, 0.44)
        border.width: 1
        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.drawerOpen = false
        }

        Item {
            anchors.fill: parent
            anchors.topMargin: 28
            anchors.bottomMargin: 64
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            Keys.onEscapePressed: ShellState.drawerOpen = false

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width, 960)
            height: parent.height
            spacing: 22

            // Centered Launchpad Search Bar + Category Pills + Close
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        source: Theme.brandIcon
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Rectangle {
                        Layout.preferredWidth: Math.min(460, parent.width > 0 ? parent.width : 460)
                        implicitWidth: 420
                        Layout.preferredHeight: 42
                        radius: Theme.radiusPill
                        color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.72)
                        border.width: searchInput.activeFocus ? 2 : 1
                        border.color: searchInput.activeFocus ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.75)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 10

                            YohakuGlyph { icon: "search"; size: 18; color: Theme.primary }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                font.family: Theme.fontUi
                                font.pixelSize: 14
                                color: Theme.fgOnSurface
                                clip: true
                                onTextChanged: {
                                    drawer.searchQuery = text;
                                    fileDebounce.restart();
                                }
                                Keys.onEscapePressed: ShellState.drawerOpen = false
                                Keys.onReturnPressed: {
                                    const q = drawer.searchQuery.trim();
                                    const explicitSmart = q.startsWith("=") || q.startsWith(">") || q.startsWith("!") || q.startsWith("?") || q.startsWith("@") || q.startsWith("/") || q.startsWith("~");
                                    if (drawer.smartActions.length > 0 && (explicitSmart || drawer.filteredApps.length === 0)) {
                                        drawer.executeSmartAction(drawer.smartActions[0]);
                                    } else if (drawer.filteredApps.length > 0) {
                                        drawer.filteredApps[0].execute();
                                        ShellState.drawerOpen = false;
                                    } else if (drawer.smartActions.length > 0) {
                                        drawer.executeSmartAction(drawer.smartActions[0]);
                                    }
                                }

                                Text {
                                    visible: searchInput.text.length === 0
                                    text: "Search apps, =math, @windows, >cmd, ?web, /files..."
                                    font: searchInput.font
                                    color: Theme.fgOnSurfaceVariant
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 19
                        color: closeMa.containsMouse
                               ? Theme.colorWithAlpha(Theme.surfaceLowest, 0.85)
                               : Theme.colorWithAlpha(Theme.surfaceLowest, 0.55)
                        border.width: 1
                        border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)
                        YohakuGlyph { anchors.centerIn: parent; icon: "close"; size: 18; color: Theme.fgOnSurface }
                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.drawerOpen = false
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Repeater {
                        model: ["All", "Productivity", "Developer", "System"]
                        delegate: YohakuChip {
                            required property string modelData
                            text: modelData === "All" ? "All Apps" : modelData
                            active: drawer.activeCategory === modelData
                            backgroundColor: active
                                             ? Theme.primary
                                             : Theme.colorWithAlpha(Theme.surfaceLowest, 0.58)
                            onClicked: drawer.activeCategory = modelData
                        }
                    }
                }
            }

            // Smart Command, Calculator, Window Switcher & File Matches
            ColumnLayout {
                visible: drawer.smartActions.length > 0
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: drawer.smartActions
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: Theme.radiusMd
                        color: smartMa.containsMouse || index === 0
                               ? Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.42 : 0.72)
                               : Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.28 : 0.50)
                        border.width: 1
                        border.color: index === 0 ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.55)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 12

                            YohakuGlyph {
                                icon: modelData.icon || "bolt"
                                size: 20
                                color: Theme.primary
                            }

                            Column {
                                Layout.fillWidth: true
                                Text {
                                    width: parent.width
                                    text: modelData.title || ""
                                    font.family: Theme.fontUi
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: Theme.fgOnSurface
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.subtitle || ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.fgOnSurfaceVariant
                                    elide: Text.ElideMiddle
                                }
                            }
                        }

                        MouseArea {
                            id: smartMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: drawer.executeSmartAction(modelData)
                        }
                    }
                }
            }

            // macOS Launchpad Icon Grid floating directly on blurred backdrop
            GridView {
                id: appGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cacheBuffer: 120
                cellWidth: Math.max(138, Math.floor(width / Math.max(4, Math.floor(width / 156))))
                cellHeight: 128
                model: drawer.filteredApps

                delegate: Item {
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 8
                        radius: Theme.radiusLg
                        color: tileMa.containsMouse
                               ? Theme.colorWithAlpha(Theme.surfaceLowest, Theme.isDark ? 0.24 : 0.48)
                               : "transparent"
                        border.width: tileMa.containsMouse ? 1 : 0
                        border.color: Theme.colorWithAlpha(Theme.primary, 0.55)
                        scale: tileMa.containsMouse ? 1.04 : 1.0
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 18
                            spacing: 10

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 56; height: 56

                                Rectangle {
                                    visible: !modelData.icon
                                    anchors.fill: parent
                                    radius: 16
                                    color: Theme.colorWithAlpha(Theme.primary, 0.20)
                                    YohakuGlyph {
                                        anchors.centerIn: parent
                                        icon: "apps"
                                        size: 30
                                        color: Theme.primary
                                    }
                                }

                                IconImage {
                                    visible: modelData.icon !== ""
                                    anchors.centerIn: parent
                                    implicitSize: 52
                                    source: modelData.icon ? Theme.resolveIconUrl(modelData.icon, "apps") : ""
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.name
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Theme.fgOnSurface
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                            }
                        }

                        MouseArea {
                            id: tileMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                modelData.execute();
                                ShellState.drawerOpen = false;
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
