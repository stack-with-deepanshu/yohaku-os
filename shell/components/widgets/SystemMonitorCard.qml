import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services"

// Interactive Live System Monitor Card shared between Desktop Widget (WlrLayer.Bottom) and TopBar HUD Overlay.
Rectangle {
    id: card

    property bool showCloseButton: false
    property bool expanded: true
    property int activeTab: 0 // 0: Overview, 1: Processes, 2: Disk & Net
    property Item dragTarget: null
    property string screenName: ""
    signal closeRequested()
    signal dragFinished(real xPos, real yPos)
    signal resetPositionRequested()

    implicitWidth: 336
    implicitHeight: mainCol.implicitHeight + 28
    radius: Theme.radiusLg
    color: Theme.colorWithAlpha(Theme.surfaceLow, Theme.isDark ? 0.84 : 0.90)
    border.width: 1
    border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.72)

    function barColorFor(pct: real, normalCol: color): color {
        if (pct >= 85) return Theme.error;
        if (pct >= 65) return Theme.secondary;
        return normalCol;
    }

    Connections {
        target: SystemStats
        function onHistoryUpdated() {
            sparkCanvas.requestPaint();
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12

        // ============================================================
        // Header Row: Movable Drag Handle + Pulse Title + Controls
        // ============================================================
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 30

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 9
                        color: dragMa.containsMouse || dragMa.drag.active
                               ? Theme.colorWithAlpha(Theme.primary, 0.28)
                               : Theme.colorWithAlpha(Theme.primary, 0.16)
                        YohakuGlyph {
                            anchors.centerIn: parent
                            icon: (card.dragTarget && (dragMa.containsMouse || dragMa.drag.active)) ? "open_with" : "monitoring"
                            size: 16
                            color: Theme.primary
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: "System Monitor"
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            color: Theme.fgOnSurface
                        }
                        Text {
                            text: `Up ${SystemStats.uptimeText} · Load ${SystemStats.loadText}`
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.fgOnSurfaceVariant
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    YohakuGlyph {
                        visible: card.dragTarget !== null
                        icon: "drag_indicator"
                        size: 15
                        color: dragMa.containsMouse ? Theme.primary : Theme.outline
                    }
                }

                MouseArea {
                    id: dragMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: card.dragTarget
                                 ? (drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                                 : Qt.ArrowCursor
                    drag.target: card.dragTarget
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 10
                    drag.maximumX: (card.dragTarget && card.dragTarget.parent)
                                   ? Math.max(10, card.dragTarget.parent.width - card.dragTarget.width - 10)
                                   : 4000
                    drag.minimumY: 10
                    drag.maximumY: (card.dragTarget && card.dragTarget.parent)
                                   ? Math.max(10, card.dragTarget.parent.height - card.dragTarget.height - 14)
                                   : 4000
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton && card.dragTarget) {
                            const pt = mapToItem(card.dragTarget.parent, mouse.x, mouse.y);
                            ShellState.openContextMenu(card.screenName, pt.x, pt.y, "sysmon", null);
                        }
                    }
                    onDoubleClicked: {
                        if (card.dragTarget) card.resetPositionRequested();
                    }
                    onReleased: {
                        if (card.dragTarget) {
                            card.dragFinished(card.dragTarget.x, card.dragTarget.y);
                        }
                    }
                }
            }

            // Pause / Resume live polling
            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 8
                color: pauseMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: SystemStats.paused ? "play_arrow" : "pause"
                    size: 15
                    color: SystemStats.paused ? Theme.secondary : Theme.primary
                }
                MouseArea {
                    id: pauseMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemStats.togglePause()
                }
            }

            // Expand / Compact Details
            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 8
                color: expMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                YohakuGlyph {
                    anchors.centerIn: parent
                    icon: card.expanded ? "unfold_less" : "unfold_more"
                    size: 15
                    color: Theme.fgOnSurface
                }
                MouseArea {
                    id: expMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.expanded = !card.expanded
                }
            }

            // Open btop / htop in Terminal
            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 8
                color: termMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                YohakuGlyph { anchors.centerIn: parent; icon: "terminal"; size: 14; color: Theme.primary }
                MouseArea {
                    id: termMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (card.showCloseButton) card.closeRequested();
                        SystemStats.openTerminalMonitor();
                    }
                }
            }

            Rectangle {
                visible: card.showCloseButton
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 8
                color: clsMa.containsMouse ? Theme.errorContainer : Theme.surfaceContainer
                YohakuGlyph { anchors.centerIn: parent; icon: "close"; size: 14; color: clsMa.containsMouse ? Theme.error : Theme.fgOnSurface }
                MouseArea {
                    id: clsMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.closeRequested()
                }
            }
        }

        // ============================================================
        // 3 Live Metric Metric Tiles (clickable to switch tabs!)
        // ============================================================
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // CPU Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 12
                color: Theme.surfaceContainer
                border.width: 1
                border.color: card.activeTab === 0 ? Theme.colorWithAlpha(Theme.primary, 0.65) : Theme.colorWithAlpha(Theme.outlineVariant, 0.5)

                Column {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 4
                    Text { text: "CPU"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                    Text {
                        text: `${SystemStats.cpuPct}%`
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: card.barColorFor(SystemStats.cpuPct, Theme.primary)
                    }
                    Rectangle {
                        width: parent.width; height: 4; radius: 2
                        color: Theme.surfaceHighest
                        Rectangle {
                            width: Math.max(4, parent.width * Math.min(1, SystemStats.cpuPct / 100.0))
                            height: parent.height; radius: 2
                            color: card.barColorFor(SystemStats.cpuPct, Theme.primary)
                            Behavior on width { NumberAnimation { duration: Theme.animDock } }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { card.activeTab = 0; card.expanded = true; }
                }
            }

            // RAM Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 12
                color: Theme.surfaceContainer
                border.width: 1
                border.color: card.activeTab === 1 ? Theme.colorWithAlpha(Theme.secondary, 0.65) : Theme.colorWithAlpha(Theme.outlineVariant, 0.5)

                Column {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 4
                    Text { text: "Memory"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                    Text {
                        text: `${SystemStats.memUsedGb.toFixed(1)}G`
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: card.barColorFor(SystemStats.memPct, Theme.secondary)
                    }
                    Rectangle {
                        width: parent.width; height: 4; radius: 2
                        color: Theme.surfaceHighest
                        Rectangle {
                            width: Math.max(4, parent.width * Math.min(1, SystemStats.memPct / 100.0))
                            height: parent.height; radius: 2
                            color: card.barColorFor(SystemStats.memPct, Theme.secondary)
                            Behavior on width { NumberAnimation { duration: Theme.animDock } }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { card.activeTab = 1; card.expanded = true; SystemStats.setSortKey("pmem"); }
                }
            }

            // Temp & Disk Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 12
                color: Theme.surfaceContainer
                border.width: 1
                border.color: card.activeTab === 2 ? Theme.colorWithAlpha(Theme.tertiary, 0.65) : Theme.colorWithAlpha(Theme.outlineVariant, 0.5)

                Column {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 4
                    Text { text: SystemStats.tempC > 0 ? "Temp" : "Disk /"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                    Text {
                        text: SystemStats.tempC > 0 ? `${SystemStats.tempC}°C` : `${SystemStats.diskPct}%`
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: SystemStats.tempC > 75 ? Theme.error : Theme.tertiary
                    }
                    Rectangle {
                        width: parent.width; height: 4; radius: 2
                        color: Theme.surfaceHighest
                        Rectangle {
                            readonly property real ratio: SystemStats.tempC > 0 ? Math.min(1, SystemStats.tempC / 100.0) : Math.min(1, SystemStats.diskPct / 100.0)
                            width: Math.max(4, parent.width * ratio)
                            height: parent.height; radius: 2
                            color: SystemStats.tempC > 75 ? Theme.error : Theme.tertiary
                            Behavior on width { NumberAnimation { duration: Theme.animDock } }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { card.activeTab = 2; card.expanded = true; }
                }
            }
        }

        // ============================================================
        // Expanded Interactive Section: Tabs + Live Graphs / Procs / Net
        // ============================================================
        ColumnLayout {
            visible: card.expanded
            Layout.fillWidth: true
            spacing: 10

            // Tab Switcher
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                YohakuChip { text: "Live Graph"; active: card.activeTab === 0; onClicked: card.activeTab = 0 }
                YohakuChip { text: "Processes"; active: card.activeTab === 1; onClicked: card.activeTab = 1 }
                YohakuChip { text: "Disk & Net"; active: card.activeTab === 2; onClicked: card.activeTab = 2 }
                Item { Layout.fillWidth: true }
                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 12
                    color: refMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer
                    YohakuGlyph { anchors.centerIn: parent; icon: "refresh"; size: 14; color: Theme.fgOnSurfaceVariant }
                    MouseArea {
                        id: refMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: SystemStats.refreshNow()
                    }
                }
            }

            // Tab 0: Live CPU & RAM Sparkline Canvas
            Rectangle {
                visible: card.activeTab === 0
                Layout.fillWidth: true
                Layout.preferredHeight: 96
                radius: 12
                color: Theme.surfaceLowest
                border.width: 1
                border.color: Theme.colorWithAlpha(Theme.outlineVariant, 0.5)

                Canvas {
                    id: sparkCanvas
                    anchors.fill: parent
                    anchors.margins: 10

                    readonly property color cpuCol: Theme.primary
                    readonly property color memCol: Theme.secondary
                    readonly property color gridCol: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)

                    onCpuColChanged: requestPaint()
                    onMemColChanged: requestPaint()
                    onWidthChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        const w = width;
                        const h = height;
                        ctx.reset();
                        if (w <= 4 || h <= 4) return;

                        // Subtle horizontal gridlines
                        ctx.strokeStyle = gridCol.toString();
                        ctx.lineWidth = 1;
                        for (let g = 1; g <= 3; ++g) {
                            const gy = Math.round((h * g) / 4) + 0.5;
                            ctx.beginPath();
                            ctx.moveTo(0, gy);
                            ctx.lineTo(w, gy);
                            ctx.stroke();
                        }

                        function drawSeries(vals, colStr, fillAlpha) {
                            if (!vals || vals.length < 2) return;
                            const step = w / (vals.length - 1);
                            ctx.beginPath();
                            for (let i = 0; i < vals.length; ++i) {
                                const px = i * step;
                                const py = h - Math.max(0, Math.min(100, vals[i])) / 100.0 * (h - 4) - 2;
                                if (i === 0) ctx.moveTo(px, py);
                                else ctx.lineTo(px, py);
                            }
                            ctx.strokeStyle = colStr;
                            ctx.lineWidth = 2;
                            ctx.stroke();

                            ctx.lineTo((vals.length - 1) * step, h);
                            ctx.lineTo(0, h);
                            ctx.closePath();
                            ctx.fillStyle = fillAlpha;
                            ctx.fill();
                        }

                        drawSeries(SystemStats.memHistory, memCol.toString(), Theme.colorWithAlpha(memCol, 0.14).toString());
                        drawSeries(SystemStats.cpuHistory, cpuCol.toString(), Theme.colorWithAlpha(cpuCol, 0.22).toString());
                    }
                }

                Row {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 12
                    Row {
                        spacing: 4
                        Rectangle { width: 8; height: 8; radius: 4; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: `CPU ${SystemStats.cpuPct}%`; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.fgOnSurface }
                    }
                    Row {
                        spacing: 4
                        Rectangle { width: 8; height: 8; radius: 4; color: Theme.secondary; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: `RAM ${SystemStats.memPct}%`; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.fgOnSurface }
                    }
                }
            }

            // Tab 1: Interactive Top Processes + Sort Toggle + Terminate Action
            ColumnLayout {
                visible: card.activeTab === 1
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text { Layout.fillWidth: true; text: "Top Running Processes"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnSurfaceVariant }
                    YohakuChip { text: "Sort: CPU"; active: SystemStats.sortKey === "pcpu"; onClicked: SystemStats.setSortKey("pcpu") }
                    YohakuChip { text: "Sort: RAM"; active: SystemStats.sortKey === "pmem"; onClicked: SystemStats.setSortKey("pmem") }
                }

                Repeater {
                    model: SystemStats.topProcesses
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 8
                        color: pRowMa.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                                color: Theme.fgOnSurface
                                elide: Text.ElideRight
                            }
                            Text {
                                text: `C ${modelData.cpu}%`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.primary
                            }
                            Text {
                                text: `M ${modelData.mem}%`
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.secondary
                            }

                            Rectangle {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                radius: 9
                                color: killMa.containsMouse ? Theme.error : Theme.colorWithAlpha(Theme.error, 0.16)
                                YohakuGlyph {
                                    anchors.centerIn: parent
                                    icon: "close"
                                    size: 12
                                    color: killMa.containsMouse ? "#FFFFFF" : Theme.error
                                }
                                MouseArea {
                                    id: killMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemStats.killProcess(modelData.pid)
                                }
                            }
                        }

                        MouseArea {
                            id: pRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            z: -1
                        }
                    }
                }
            }

            // Tab 2: Storage, Swap & Live Network Speeds
            ColumnLayout {
                visible: card.activeTab === 2
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    radius: 10
                    color: Theme.surfaceContainer
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 8; spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Root Storage (/)"; font.family: Theme.fontUi; font.pixelSize: 11; color: Theme.fgOnSurface }
                            Text { text: `${SystemStats.diskUsedStr} / ${SystemStats.diskTotalStr} (${SystemStats.diskPct}%)`; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                        }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 3; color: Theme.surfaceHighest
                            Rectangle {
                                width: Math.max(4, parent.width * Math.min(1, SystemStats.diskPct / 100.0))
                                height: parent.height; radius: 3; color: Theme.primary
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 10; color: Theme.surfaceContainer
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Download"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.formatSpeed(SystemStats.netDownKbps); font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.primary }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 10; color: Theme.surfaceContainer
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Upload"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.formatSpeed(SystemStats.netUpKbps); font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.secondary }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 10; color: Theme.surfaceContainer
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "RAM / Swap"; font.family: Theme.fontUi; font.pixelSize: 10; color: Theme.fgOnSurfaceVariant }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: `${SystemStats.memUsedGb.toFixed(1)}G / ${SystemStats.swapUsedGb.toFixed(1)}G`; font.family: Theme.fontMono; font.pixelSize: 10; color: Theme.fgOnSurface }
                        }
                    }
                }
            }
        }
    }
}
