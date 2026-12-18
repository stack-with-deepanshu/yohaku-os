import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

PanelWindow {
    id: mcWin

    required property var modelData
    screen: modelData

    readonly property bool isExposeMode: ShellState.appExposeOpen
    readonly property bool shown: ShellState.missionControlOpen || ShellState.appExposeOpen
    visible: shown

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-mission-control"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property string targetAppId: ""
    property string searchQuery: ""

    function captureExposeAppId(): string {
        const focused = (MangoIpc.focusedClient && MangoIpc.focusedClient.appid) ? String(MangoIpc.focusedClient.appid) : "";
        if (focused !== "") return focused.toLowerCase();
        const list = ToplevelManager.toplevels.values || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i].activated && list[i].appId) return String(list[i].appId).toLowerCase();
        }
        return "";
    }

    readonly property var windowsModel: {
        const list = ToplevelManager.toplevels.values || [];
        const q = searchQuery.trim().toLowerCase();
        const exposeApp = isExposeMode ? targetAppId : "";
        const out = [];
        for (let i = 0; i < list.length; ++i) {
            const t = list[i];
            const aid = String(t.appId || "");
            const ttl = String(t.title || "");
            if (exposeApp !== "" && aid.toLowerCase() !== exposeApp) {
                continue;
            }
            if (q !== "" && !aid.toLowerCase().includes(q) && !ttl.toLowerCase().includes(q)) {
                continue;
            }
            out.push(t);
        }
        out.sort((a, b) => {
            if (!!a.activated !== !!b.activated) return a.activated ? -1 : 1;
            if (!!a.minimized !== !!b.minimized) return a.minimized ? 1 : -1;
            return String(a.appId || "").localeCompare(String(b.appId || ""));
        });
        return out;
    }

    function activateWindow(tl: var): void {
        if (!tl) return;
        if (tl.minimized) {
            tl.minimized = false;
        }
        tl.activate();
        ShellState.closeAllPopups();
    }

    onShownChanged: {
        if (shown) {
            searchQuery = "";
            if (mcSearch) mcSearch.text = "";
            targetAppId = isExposeMode ? captureExposeAppId() : "";
            mcFocusRoot.forceActiveFocus();
        }
    }

    onIsExposeModeChanged: {
        if (shown) {
            targetAppId = isExposeMode ? captureExposeAppId() : "";
        }
    }

    Rectangle {
        id: mcFocusRoot
        anchors.fill: parent
        color: Theme.colorWithAlpha(Theme.surfaceDim, 0.78)
        focus: mcWin.shown

        Keys.onEscapePressed: ShellState.closeAllPopups()

        // Click background backdrop to dismiss
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: ShellState.closeAllPopups()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 36
            spacing: 20

            // Top Header: Mode title + Search + Workspaces strip + Mode Switch
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 18
                color: Theme.colorWithAlpha(Theme.surfaceLow, 0.94)
                border.width: 1
                border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.55)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 12

                    YohakuGlyph {
                        icon: mcWin.isExposeMode ? "view_carousel" : "dashboard"
                        size: 20
                        color: Theme.primary
                    }

                    Column {
                        Text {
                            text: mcWin.isExposeMode
                                  ? `App Exposé${mcWin.targetAppId ? " · " + mcWin.targetAppId : ""}`
                                  : "Mission Control"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            color: Theme.fgOnSurface
                        }
                        Text {
                            text: `${mcWin.windowsModel.length} window${mcWin.windowsModel.length === 1 ? "" : "s"} · 3-finger swipe or Esc`
                            font.family: Theme.fontUi
                            font.pixelSize: 11
                            color: Theme.fgOnSurfaceVariant
                        }
                    }

                    // Compact Workspace Switcher + Quick Add Space
                    Row {
                        Layout.leftMargin: 16
                        spacing: 6
                        visible: !mcWin.isExposeMode

                        Repeater {
                            model: MangoIpc.tags.slice(0, Theme.workspaceCount)
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: modelData.is_active === true
                                height: 28
                                width: Math.max(32, wsLbl.implicitWidth + 16)
                                radius: 9
                                color: active ? Theme.primary : Theme.surfaceContainer
                                Text {
                                    id: wsLbl
                                    anchors.centerIn: parent
                                    text: `S${modelData.index}`
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    color: active ? Theme.fgOnPrimary : Theme.fgOnSurface
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        MangoIpc.switchTag(modelData.index);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: Theme.workspaceCount < 9
                            width: 28
                            height: 28
                            radius: 9
                            color: addWsMcMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                            YohakuGlyph { anchors.centerIn: parent; icon: "add"; size: 15; color: Theme.primary }
                            MouseArea {
                                id: addWsMcMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.setSetting("shell.workspaceCount", Theme.workspaceCount + 1)
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Inline filter search
                    Rectangle {
                        Layout.preferredWidth: 220
                        Layout.preferredHeight: 34
                        radius: 10
                        color: Theme.surfaceContainer
                        border.width: 1
                        border.color: mcSearch.activeFocus ? Theme.primary : Theme.colorWithAlpha(Theme.outlineVariant, 0.4)

                        TextInput {
                            id: mcSearch
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            color: Theme.fgOnSurface
                            selectionColor: Theme.primary
                            onTextChanged: mcWin.searchQuery = text
                            Keys.onEscapePressed: ShellState.closeAllPopups()
                            Keys.onReturnPressed: {
                                if (mcWin.windowsModel.length > 0) {
                                    mcWin.activateWindow(mcWin.windowsModel[0]);
                                }
                            }
                            Text {
                                visible: mcSearch.text === ""
                                text: "Filter windows..."
                                font: mcSearch.font
                                color: Theme.fgOnSurfaceVariant
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    YohakuChip {
                        text: mcWin.isExposeMode ? "All Windows" : "App Exposé"
                        active: mcWin.isExposeMode
                        onClicked: {
                            if (mcWin.isExposeMode) {
                                ShellState.toggleMissionControl();
                            } else {
                                ShellState.toggleAppExpose();
                            }
                        }
                    }
                }
            }

            // Empty State
            Item {
                visible: mcWin.windowsModel.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    YohakuGlyph { anchors.horizontalCenter: parent.horizontalCenter; icon: "web_asset_off"; size: 40; color: Theme.fgOnSurfaceVariant }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: mcWin.isExposeMode ? "No other windows open for this application" : "No open windows right now"
                        font.family: Theme.fontDisplay
                        font.pixelSize: 16
                        color: Theme.fgOnSurface
                    }
                    YohakuChip {
                        visible: mcWin.isExposeMode
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Show All Open Windows"
                        onClicked: ShellState.toggleMissionControl()
                    }
                }
            }

            // Responsive Window Cards Grid
            GridView {
                visible: mcWin.windowsModel.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                readonly property int cols: Math.max(1, Math.min(4, Math.floor(width / 290)))
                cellWidth: Math.floor(width / cols)
                cellHeight: 196
                model: mcWin.windowsModel

                delegate: Item {
                    required property var modelData
                    readonly property var entry: DesktopEntries.heuristicLookup(modelData.appId || "")
                    readonly property string appIcon: Theme.resolveIconUrl(
                        (entry && entry.icon) ? entry.icon : (modelData.appId || "application-x-executable"),
                        "application-x-executable")
                    readonly property string appLabel: (entry && entry.name) ? entry.name : (modelData.appId || "Window")

                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        id: winCard
                        anchors.fill: parent
                        anchors.margins: 10
                        radius: 18
                        color: cardMa.containsMouse
                               ? Theme.colorWithAlpha(Theme.surfaceHigh, 0.96)
                               : Theme.colorWithAlpha(Theme.surfaceLow, 0.92)
                        border.width: modelData.activated ? 2 : 1
                        border.color: modelData.activated
                                      ? Theme.primary
                                      : Theme.colorWithAlpha(Theme.outlineVariant, 0.55)
                        scale: cardMa.containsMouse ? 1.02 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mcWin.activateWindow(modelData)
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            // Card Top Row: App Icon + App Name + Minimize & Close controls
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Image {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    source: appIcon
                                    sourceSize: Qt.size(48, 48)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        width: parent.width
                                        text: appLabel
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        color: Theme.fgOnSurface
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.activated ? "Active" : (modelData.minimized ? "Minimized" : "Open")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: modelData.activated ? Theme.primary : Theme.fgOnSurfaceVariant
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    radius: 12
                                    color: minCardMa.containsMouse ? "#FBBF24" : "#F59E0B"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "–"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                        color: "#FFFFFF"
                                    }
                                    MouseArea {
                                        id: minCardMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true;
                                            modelData.minimized = !modelData.minimized;
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    radius: 12
                                    color: clsCardMa.containsMouse ? "#FB7185" : "#F43F5E"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: "#FFFFFF"
                                    }
                                    MouseArea {
                                        id: clsCardMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true;
                                            modelData.close();
                                        }
                                    }
                                }
                            }

                            // Window Title Banner
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 12
                                color: Theme.surfaceContainer
                                border.width: 1
                                border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.32)

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    text: modelData.title || appLabel
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    color: Theme.fgOnSurface
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
