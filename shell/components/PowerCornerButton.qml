import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// Larger Red-Palette Power Button sculpted into a smooth Caelestia Morph corner ear.
// Curves seamlessly out past LeftRail & BottomBezel to overlay the wallpaper corner cleanly.
PanelWindow {
    id: powerCorner

    required property var modelData
    screen: modelData

    WlrLayershell.layer: (ShellState.powerMenuOpen || ShellState.drawerOpen) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "yohaku-power-corner"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        bottom: true
    }

    readonly property int railW: Theme.leftRailWidth
    implicitWidth: railW + 18
    implicitHeight: 68
    mask: Region { item: pwrCircle; radius: 24 }
    color: "transparent"

    readonly property color crimsonBase: Theme.isDark ? "#E0314B" : "#C9213B"
    readonly property color crimsonHover: Theme.isDark ? "#F2445E" : "#DE2B47"
    readonly property color crimsonHalo: Theme.isDark ? "#66FF546C" : "#44D92D45"
    readonly property color crimsonBorder: Theme.isDark ? "#FF92A2" : "#9E162B"

    // Organic Caelestia Morph collar curving smoothly from LeftRail around the button to BottomBezel (8px)
    Canvas {
        id: collarCanvas
        anchors.fill: parent

        readonly property color fillCol: Theme.surfaceLow
        readonly property color lineCol: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
        readonly property int rw: powerCorner.railW

        onFillColChanged: requestPaint()
        onLineColChanged: requestPaint()
        onRwChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            const r = rw;
            ctx.reset();
            ctx.fillStyle = fillCol.toString();
            ctx.strokeStyle = lineCol.toString();
            ctx.lineWidth = 1;

            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(r, 0);
            ctx.bezierCurveTo(r, 14, r + 13, 14, r + 13, 36);
            ctx.bezierCurveTo(r + 13, 51, r + 15, h - 8, w, h - 8);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(r - 0.5, 0);
            ctx.bezierCurveTo(r - 0.5, 14, r + 12.5, 14, r + 12.5, 36);
            ctx.bezierCurveTo(r + 12.5, 51, r + 14.5, h - 8.5, w, h - 8.5);
            ctx.stroke();
        }
    }

    // Soft outer crimson halo hugging the power pill
    Rectangle {
        width: 52
        height: 52
        radius: 26
        anchors.centerIn: pwrCircle
        color: "transparent"
        border.width: pwrMa.containsMouse || ShellState.powerMenuOpen ? 3 : 2
        border.color: powerCorner.crimsonHalo
        scale: pwrCircle.scale
        Behavior on border.width { NumberAnimation { duration: Theme.animFast } }
    }

    // Large Red Palette Circular Power Button overlaying onto the wallpaper curve
    Rectangle {
        id: pwrCircle
        x: Math.max(4, Math.round((powerCorner.railW - 44) / 2) + 4)
        y: 14
        width: 48
        height: 48
        radius: 24
        color: (pwrMa.containsMouse || ShellState.powerMenuOpen) ? powerCorner.crimsonHover : powerCorner.crimsonBase
        border.width: 1.5
        border.color: powerCorner.crimsonBorder
        scale: pwrMa.containsMouse ? 1.07 : 1.0

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

        YohakuGlyph {
            anchors.centerIn: parent
            icon: "power_settings_new"
            size: 23
            color: "#FFFFFF"
        }

        MouseArea {
            id: pwrMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.togglePowerMenu()
        }
    }
}
