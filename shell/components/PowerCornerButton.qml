import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// Larger Red-Palette Power Button sculpted into a smooth Caelestia Morph corner ear.
// Curves seamlessly out past LeftRail (46px) & BottomBezel (8px) to overlay the wallpaper corner.
PanelWindow {
    id: powerCorner

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "yohaku-power-corner"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        bottom: true
    }

    implicitWidth: 64
    implicitHeight: 68
    mask: Region { item: pwrCircle; radius: 24 }
    color: "transparent"

    readonly property color crimsonBase: Theme.isDark ? "#E0314B" : "#C9213B"
    readonly property color crimsonHover: Theme.isDark ? "#F2445E" : "#DE2B47"
    readonly property color crimsonHalo: Theme.isDark ? "#66FF546C" : "#44D92D45"
    readonly property color crimsonBorder: Theme.isDark ? "#FF92A2" : "#9E162B"

    // Organic Caelestia Morph collar curving smoothly from LeftRail (46px) around the button to BottomBezel (8px)
    Canvas {
        id: collarCanvas
        anchors.fill: parent

        readonly property color fillCol: Theme.surfaceLow
        readonly property color lineCol: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)

        onFillColChanged: requestPaint()
        onLineColChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.reset();
            ctx.fillStyle = fillCol.toString();
            ctx.strokeStyle = lineCol.toString();
            ctx.lineWidth = 1;

            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(46, 0);
            ctx.bezierCurveTo(46, 14, 59, 14, 59, 36);
            ctx.bezierCurveTo(59, 51, 61, h - 8, w, h - 8);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(45.5, 0);
            ctx.bezierCurveTo(45.5, 14, 58.5, 14, 58.5, 36);
            ctx.bezierCurveTo(58.5, 51, 60.5, h - 8.5, w, h - 8.5);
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
        x: 6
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
