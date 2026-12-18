import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// Wayland Overlay Context Menu & Folder/Rename Modal Prompt.
// Stays cleanly inset inside the Caelestia borders (never obscuring outer curves or bevels).
PanelWindow {
    id: ctxWin

    required property var modelData
    screen: modelData

    readonly property bool isTargetScreen: ShellState.contextMenuScreenName === "" || ShellState.contextMenuScreenName === (modelData.name || "")
    visible: isTargetScreen && (ShellState.contextMenuOpen || ShellState.promptDialogOpen)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-context-menu"
    WlrLayershell.keyboardFocus: ShellState.promptDialogOpen
                               ? WlrKeyboardFocus.Exclusive
                               : (ShellState.contextMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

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

    function syncPromptFocus(): void {
        if (ShellState.promptDialogOpen && isTargetScreen) {
            promptInput.text = ShellState.promptDefaultValue || "";
            Qt.callLater(() => {
                promptInput.forceActiveFocus();
                promptInput.selectAll();
            });
        }
    }

    onVisibleChanged: syncPromptFocus()

    Connections {
        target: ShellState
        function onPromptDialogOpenChanged() {
            ctxWin.syncPromptFocus();
        }
    }

    readonly property var menuItems: {
        const k = ShellState.contextMenuKind;
        const tgt = ShellState.contextMenuTarget;
        if (k === "desktopEntry" && tgt) {
            const batch = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries : null;
            if (batch) {
                return [
                    { id: "open", icon: "open_in_new", label: `Open ${batch.length} Items`, danger: false },
                    { id: "preview_entry", icon: "visibility", label: "Quick Look (Space)", danger: false },
                    { id: "sep", separator: true },
                    { id: "copy_entry", icon: "content_copy", label: `Copy ${batch.length} Items`, danger: false },
                    { id: "cut_entry", icon: "content_cut", label: `Cut ${batch.length} Items`, danger: false },
                    { id: "reset_icon", icon: "restart_alt", label: "Reset Selected Positions", danger: false },
                    { id: "sep2", separator: true },
                    { id: "trash", icon: "delete", label: `Move ${batch.length} Items to Trash`, danger: true }
                ];
            }
            const arr = [
                { id: "open", icon: tgt.isDir ? "folder_open" : "open_in_new", label: tgt.isDir ? "Open Folder" : "Open File", danger: false },
                { id: "preview_entry", icon: "visibility", label: "Quick Look (Space)", danger: false }
            ];
            if (tgt.isDir) {
                arr.push({ id: "term_dir", icon: "terminal", label: "Open Terminal Here", danger: false });
            }
            arr.push(
                { id: "copy_entry", icon: "content_copy", label: "Copy", danger: false },
                { id: "cut_entry", icon: "content_cut", label: "Cut", danger: false },
                { id: "duplicate_entry", icon: "file_copy", label: "Duplicate", danger: false },
                { id: "rename", icon: "edit", label: "Rename...", danger: false },
                { id: "sep", separator: true },
                { id: "reset_icon", icon: "restart_alt", label: "Reset Icon Position", danger: false },
                { id: "trash", icon: "delete", label: "Move to Trash", danger: true }
            );
            return arr;
        }
        if (k === "sysmon") {
            return [
                { id: "open_btop", icon: "terminal", label: "Open btop / htop", danger: false },
                { id: "reset_sysmon", icon: "restart_alt", label: "Reset Widget Position", danger: false },
                { id: "hide_sysmon", icon: "visibility_off", label: "Hide System Monitor", danger: false },
                { id: "sep", separator: true },
                { id: "shell_settings", icon: "settings", label: "Widget Settings...", danger: false }
            ];
        }
        if (k === "dockApp" && tgt) {
            const pinnedList = Theme.pinnedApps || [];
            const aid = (tgt.appId || "").toLowerCase();
            let isPinned = false;
            for (let i = 0; i < pinnedList.length; ++i) {
                if ((pinnedList[i] || "").toLowerCase() === aid) {
                    isPinned = true;
                    break;
                }
            }
            const arr = [
                { id: "dock_open", icon: tgt.toplevel ? "open_in_new" : "play_arrow", label: tgt.toplevel ? "Focus Window" : "Launch App", danger: false },
                { id: "dock_pin", icon: "keep", label: isPinned ? "Unpin from Dock" : "Pin to Dock", danger: false }
            ];
            if (tgt.toplevel) {
                arr.push({ id: "dock_close", icon: "close", label: "Close Window", danger: true });
            }
            arr.push(
                { id: "sep", separator: true },
                { id: "move_dock", icon: Theme.dockPosition === "left" ? "dock_to_bottom" : "dock_to_left", label: Theme.dockPosition === "left" ? "Move Dock to Bottom Notch" : "Move Dock to Left Sidebar", danger: false }
            );
            return arr;
        }
        if (k === "dock" || k === "rail") {
            return [
                { id: "move_dock", icon: Theme.dockPosition === "left" ? "dock_to_bottom" : "dock_to_left", label: Theme.dockPosition === "left" ? "Move Dock to Bottom Notch" : "Move Dock into Left Sidebar", danger: false },
                { id: "toggle_autohide", icon: "visibility", label: Theme.dockAutoHide ? "Disable Dock Auto-Hide" : "Enable Dock Auto-Hide", danger: false },
                { id: "edit_greeting", icon: "edit_note", label: "Customize Sidebar Greeting...", danger: false },
                { id: "sep", separator: true },
                { id: "shell_settings", icon: "settings", label: "Desktop & Dock Settings...", danger: false }
            ];
        }
        return [
            { id: "new_folder", icon: "create_new_folder", label: "New Folder...", danger: false },
            { id: "new_file", icon: "note_add", label: "New Text File...", danger: false },
            { id: "paste_desktop", icon: "content_paste", label: "Paste", danger: false },
            { id: "sep", separator: true },
            { id: "term_desktop", icon: "terminal", label: "Open Terminal Here", danger: false },
            { id: "open_files", icon: "folder_open", label: "Open Desktop in Files", danger: false },
            { id: "sep2", separator: true },
            { id: "arrange_icons", icon: "grid_view", label: "Arrange Icons in Grid", danger: false },
            { id: "toggle_sysmon", icon: "monitoring", label: Theme.showSystemMonitor ? "Hide System Monitor" : "Show System Monitor", danger: false },
            { id: "move_dock", icon: Theme.dockPosition === "left" ? "dock_to_bottom" : "dock_to_left", label: Theme.dockPosition === "left" ? "Move Dock to Bottom Notch" : "Move Dock into Left Sidebar", danger: false },
            { id: "screenshot", icon: "photo_camera", label: "Take Screenshot...", danger: false },
            { id: "sep3", separator: true },
            { id: "wallpaper_settings", icon: "wallpaper", label: "Change Wallpaper...", danger: false },
            { id: "shell_settings", icon: "settings", label: "Desktop & Dock Settings...", danger: false },
            { id: "refresh", icon: "refresh", label: "Refresh Desktop", danger: false }
        ];
    }

    function executeAction(actId: string): void {
        const tgt = ShellState.contextMenuTarget;
        const sname = ctxWin.modelData.name || "";
        ShellState.contextMenuOpen = false;

        if (actId === "open" && tgt) {
            const batch = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries : null;
            if (batch) {
                for (let i = 0; i < batch.length; ++i) DesktopItems.openEntry(batch[i].path);
            } else {
                DesktopItems.openEntry(tgt.path);
            }
        } else if (actId === "preview_entry" && tgt) {
            DesktopItems.previewEntry(tgt.path);
        } else if (actId === "term_dir" && tgt) {
            DesktopItems.openTerminalHere(tgt.path);
        } else if (actId === "copy_entry" && tgt) {
            const batch = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries.map(e => e.path) : [tgt.path];
            DesktopItems.copyEntries(batch);
        } else if (actId === "cut_entry" && tgt) {
            const batch = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries.map(e => e.path) : [tgt.path];
            DesktopItems.cutEntries(batch);
        } else if (actId === "duplicate_entry" && tgt) {
            DesktopItems.duplicateEntry(tgt.name);
        } else if (actId === "paste_desktop") {
            DesktopItems.pasteToDesktop();
        } else if (actId === "rename" && tgt) {
            ShellState.openPromptDialog("rename", `Rename "${tgt.name}"`, tgt.name, tgt.name, sname);
        } else if (actId === "reset_icon" && tgt) {
            const copy = Object.assign({}, Theme.desktopIconPositions || {});
            const batch = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries : [tgt];
            for (let i = 0; i < batch.length; ++i) delete copy[batch[i].name];
            Theme.setSetting("shell.desktopIconPositions", copy);
        } else if (actId === "trash" && tgt) {
            const names = (tgt.selectedEntries && tgt.selectedEntries.length > 1) ? tgt.selectedEntries.map(e => e.name) : [tgt.name];
            DesktopItems.trashEntries(names);
        } else if (actId === "new_folder") {
            ShellState.openPromptDialog("newFolder", "Create Desktop Folder", "New Folder", "", sname);
        } else if (actId === "new_file") {
            ShellState.openPromptDialog("newFile", "Create Desktop File", "Notes.txt", "", sname);
        } else if (actId === "term_desktop") {
            DesktopItems.openTerminalHere("");
        } else if (actId === "open_files") {
            DesktopItems.openDesktopInFiles();
        } else if (actId === "arrange_icons") {
            Theme.setSetting("shell.desktopIconPositions", ({}));
            DesktopItems.refresh();
        } else if (actId === "toggle_sysmon" || actId === "hide_sysmon") {
            Theme.setSetting("shell.showSystemMonitor", !Theme.showSystemMonitor);
        } else if (actId === "open_btop") {
            SystemStats.openTerminalMonitor();
        } else if (actId === "reset_sysmon") {
            Theme.setSetting("shell.sysmonX", -1);
            Theme.setSetting("shell.sysmonY", -1);
        } else if (actId === "move_dock") {
            Theme.toggleDockPosition();
        } else if (actId === "toggle_autohide") {
            Theme.setSetting("shell.dockAutoHide", !Theme.dockAutoHide);
        } else if (actId === "edit_greeting") {
            Theme.openSettingsHub("shell");
        } else if (actId === "wallpaper_settings") {
            Theme.openSettingsHub("appearance");
        } else if (actId === "shell_settings") {
            Theme.openSettingsHub("shell");
        } else if (actId === "screenshot") {
            ShellState.toggleScreenshot(sname);
        } else if (actId === "refresh") {
            DesktopItems.refresh();
        } else if (actId === "dock_open" && tgt) {
            if (tgt.toplevel) {
                if (tgt.toplevel.minimized) tgt.toplevel.minimized = false;
                tgt.toplevel.activate();
            } else if (tgt.appId) {
                const entry = DesktopEntries.heuristicLookup(tgt.appId);
                if (entry) entry.execute();
                else Quickshell.execDetached([tgt.appId]);
            }
        } else if (actId === "dock_close" && tgt && tgt.toplevel) {
            tgt.toplevel.close();
        } else if (actId === "dock_pin" && tgt && tgt.appId) {
            const cur = (Theme.pinnedApps || []).slice();
            const lower = tgt.appId.toLowerCase();
            const idx = cur.findIndex(x => (x || "").toLowerCase() === lower);
            if (idx >= 0) cur.splice(idx, 1);
            else cur.push(tgt.appId);
            Theme.setSetting("shell.pinnedApps", cur);
        }
    }

    function submitPrompt(): void {
        const val = promptInput.text.trim();
        const mode = ShellState.promptMode;
        const tgtName = ShellState.promptTargetName;
        ShellState.promptDialogOpen = false;
        if (!val) return;
        if (mode === "newFolder") DesktopItems.createFolder(val);
        else if (mode === "newFile") DesktopItems.createTextFile(val);
        else if (mode === "rename" && tgtName) DesktopItems.renameEntry(tgtName, val);
    }

    // Dismiss background
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (ShellState.promptDialogOpen) {
                ShellState.promptDialogOpen = false;
            } else {
                ShellState.contextMenuOpen = false;
            }
        }
    }

    // Floating Right-Click Context Menu Card
    Rectangle {
        id: menuBox
        visible: ShellState.contextMenuOpen
        width: 244
        height: menuCol.implicitHeight + 16
        x: Math.max(12, Math.min(ctxWin.width - width - 12, ShellState.contextMenuX))
        y: Math.max(12, Math.min(ctxWin.height - height - 12, ShellState.contextMenuY))
        radius: Theme.radiusMd
        color: Theme.colorWithAlpha(Theme.surfaceLowest, 0.96)
        border.width: 1
        border.color: Theme.outlineVariant

        MouseArea { anchors.fill: parent }

        Column {
            id: menuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 2

            Repeater {
                model: ctxWin.menuItems
                delegate: Item {
                    required property var modelData
                    width: menuCol.width
                    height: modelData.separator ? 9 : 32

                    Rectangle {
                        visible: modelData.separator === true
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 6
                        height: 1
                        color: Theme.outlineVariant
                    }

                    Rectangle {
                        visible: !modelData.separator
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        color: mMa.containsMouse
                               ? (modelData.danger ? Theme.errorContainer : Theme.surfaceHigh)
                               : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            YohakuGlyph {
                                icon: modelData.icon || "circle"
                                size: 16
                                color: modelData.danger ? Theme.error : Theme.primary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label || ""
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: modelData.danger ? Theme.error : Theme.fgOnSurface
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: mMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ctxWin.executeAction(modelData.id)
                        }
                    }
                }
            }
        }
    }

    // Inline Wayland Modal Prompt (New Folder / New File / Rename)
    Rectangle {
        visible: ShellState.promptDialogOpen
        anchors.centerIn: parent
        width: 360
        height: 166
        radius: Theme.radiusXl
        color: Theme.surfaceLowest
        border.width: 1
        border.color: Theme.outlineVariant

        MouseArea { anchors.fill: parent }

        Keys.onEscapePressed: ShellState.promptDialogOpen = false

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            Text {
                text: ShellState.promptTitle
                font.family: Theme.fontDisplay
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: Theme.fgOnSurface
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 12
                color: Theme.surfaceLow
                border.width: promptInput.activeFocus ? 2 : 1
                border.color: promptInput.activeFocus ? Theme.primary : Theme.outlineVariant

                TextInput {
                    id: promptInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    color: Theme.fgOnSurface
                    clip: true
                    onAccepted: ctxWin.submitPrompt()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                YohakuChip {
                    text: "Cancel"
                    onClicked: ShellState.promptDialogOpen = false
                }
                YohakuChip {
                    text: ShellState.promptMode === "rename" ? "Rename" : "Create"
                    active: true
                    onClicked: ctxWin.submitPrompt()
                }
            }
        }
    }
}
