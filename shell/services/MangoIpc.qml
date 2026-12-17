pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var tags: [
        { index: 1, is_active: true, is_urgent: false, client_count: 0, open_as_floating: false, layout: "T" },
        { index: 2, is_active: false, is_urgent: false, client_count: 0, open_as_floating: false, layout: "DW" },
        { index: 3, is_active: false, is_urgent: false, client_count: 0, open_as_floating: false, layout: "S" },
        { index: 4, is_active: false, is_urgent: false, client_count: 0, open_as_floating: true, layout: "T" }
    ]
    property int activeTagIndex: 1
    property bool isFloatingMode: false
    property string activeLayoutName: "tile"
    property string activeMonitor: ""
    property var focusedClient: ({ id: 0, title: "", appid: "", is_floating: false })

    readonly property bool hasSignature: !!(Quickshell.env("MANGO_INSTANCE_SIGNATURE") || "")

    Process {
        id: watchMonitorsProc
        running: root.hasSignature
        command: ["mmsg", "watch", "all-monitors"]
        onRunningChanged: if (!running && root.hasSignature) restartMonTimer.start()
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const data = JSON.parse(line);
                    const mons = data.monitors || [];
                    const active = mons.find(m => m.active) || mons[0];
                    if (active) {
                        root.activeMonitor = active.name || "";
                        root.tags = active.tags || root.tags;
                        root.isFloatingMode = active.workspace_mode === "float";
                        root.activeLayoutName = active.layout_name || "tile";
                        const actTags = active.active_tags || [];
                        if (actTags.length > 0 && actTags[0] > 0) {
                            root.activeTagIndex = actTags[0];
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: watchFocusProc
        running: root.hasSignature
        command: ["mmsg", "watch", "focusing-client"]
        onRunningChanged: if (!running && root.hasSignature) restartFocusTimer.start()
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const data = JSON.parse(line);
                    root.focusedClient = data || ({});
                } catch (e) {}
            }
        }
    }

    Timer { id: restartMonTimer; interval: 1500; onTriggered: watchMonitorsProc.running = true }
    Timer { id: restartFocusTimer; interval: 1500; onTriggered: watchFocusProc.running = true }

    function switchTag(idx: int): void {
        Quickshell.execDetached(["mmsg", "dispatch", `view,${idx},0`]);
    }

    function toggleWorkspaceMode(): void {
        const nextFloat = !root.isFloatingMode;
        root.isFloatingMode = nextFloat;
        Quickshell.execDetached(["mmsg", "dispatch", `set_workspace_mode,${nextFloat ? "float" : "tile"}`]);
        ShellState.showOsd(nextFloat ? "filter_none" : "grid_view",
                           nextFloat ? "Free Float" : "Hybrid Tile",
                           nextFloat ? 1.0 : 0.5, false);
    }

    function switchLayout(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "switch_layout"]);
    }

    function toggleOverview(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "toggleworkspaceoverview,all"]);
    }

    function toggleFocusedFloating(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "togglefloating"]);
    }

    function minimizeFocused(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "minimized"]);
    }

    function restoreMinimized(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "restore_minimized"]);
    }

    function maximizeFocused(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "togglemaximizescreen"]);
    }

    function toggleFullscreen(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "togglefullscreen"]);
    }

    function closeFocused(): void {
        Quickshell.execDetached(["mmsg", "dispatch", "killclient"]);
    }

    function snapFocused(dir: string): void {
        Quickshell.execDetached(["mmsg", "dispatch", `snap_client,${dir}`]);
    }
}
