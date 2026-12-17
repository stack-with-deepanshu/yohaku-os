import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "widgets"

// Red-Palette Power Button nestled inside a true G1-tangent circular Caelestia Morph corner collar.
// Concentric circular rim (R = 29px) around the 46px red pill smoothly joins LeftRail & BottomBezel.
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
    readonly property int btnRadius: 23
    readonly property int collarRadius: btnRadius + 6
    readonly property int bezelH: 8

    implicitWidth: railW + 46
    implicitHeight: 84
    mask: Region { item: pwrCircle; radius: powerCorner.btnRadius }
    color: "transparent"

    readonly property int centerX: railW - 6
    readonly property int centerY: implicitHeight - bezelH - 19

    readonly property color crimsonBase: Theme.isDark ? "#E0314B" : "#C9213B"
    readonly property color crimsonHover: Theme.isDark ? "#F2445E" : "#DE2B47"
    readonly property color crimsonHalo: Theme.isDark ? "#66FF546C" : "#44D92D45"
    readonly property color crimsonBorder: Theme.isDark ? "#FF92A2" : "#9E162B"

    // True circular Caelestia corner collar with G1-tangent circular fillets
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
            const baseY = h - powerCorner.bezelH;
            const cx = powerCorner.centerX;
            const cy = powerCorner.centerY;
            const R = powerCorner.collarRadius;
            const rf1 = 14;
            const rf2 = 14;

            const x1 = r + rf1;
            const dx1 = x1 - cx;
            const dy1 = Math.sqrt(Math.max(1, (R + rf1) * (R + rf1) - dx1 * dx1));
            const y1 = cy - dy1;

            const y2 = baseY - rf2;
            const dy2 = y2 - cy;
            const dx2 = Math.sqrt(Math.max(1, (R + rf2) * (R + rf2) - dy2 * dy2));
            const x2 = cx + dx2;

            const angTop = Math.atan2(y1 - cy, x1 - cx);
            const angBot = Math.atan2(y2 - cy, x2 - cx);
            const f1End = Math.atan2(cy - y1, cx - x1);
            const f2Start = Math.atan2(cy - y2, cx - x2);

            ctx.reset();
            ctx.fillStyle = fillCol.toString();
            ctx.strokeStyle = lineCol.toString();
            ctx.lineWidth = 1;

            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(r, 0);
            ctx.lineTo(r, y1);
            ctx.arc(x1, y1, rf1, Math.PI, f1End, true);
            ctx.arc(cx, cy, R, angTop, angBot, false);
            ctx.arc(x2, y2, rf2, f2Start, Math.PI / 2, true);
            ctx.lineTo(w, baseY);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(r - 0.5, 0);
            ctx.lineTo(r - 0.5, y1);
            ctx.arc(x1, y1, rf1 - 0.5, Math.PI, f1End, true);
            ctx.arc(cx, cy, R + 0.5, angTop, angBot, false);
            ctx.arc(x2, y2, rf2 - 0.5, f2Start, Math.PI / 2, true);
            ctx.lineTo(w, baseY + 0.5);
            ctx.stroke();
        }
    }

    // Soft outer crimson halo hugging the circular button
    Rectangle {
        width: powerCorner.btnRadius * 2 + 4
        height: powerCorner.btnRadius * 2 + 4
        radius: powerCorner.btnRadius + 2
        anchors.centerIn: pwrCircle
        color: "transparent"
        border.width: pwrMa.containsMouse || ShellState.powerMenuOpen ? 3 : 2
        border.color: powerCorner.crimsonHalo
        scale: pwrCircle.scale
        Behavior on border.width { NumberAnimation { duration: Theme.animFast } }
    }

    // Red-Palette Circular Power Button centered concentrically inside the circular collar
    Rectangle {
        id: pwrCircle
        x: powerCorner.centerX - powerCorner.btnRadius
        y: powerCorner.centerY - powerCorner.btnRadius
        width: powerCorner.btnRadius * 2
        height: powerCorner.btnRadius * 2
        radius: powerCorner.btnRadius
        color: (pwrMa.containsMouse || ShellState.powerMenuOpen) ? powerCorner.crimsonHover : powerCorner.crimsonBase
        border.width: 1.5
        border.color: powerCorner.crimsonBorder
        scale: pwrMa.containsMouse ? 1.07 : 1.0

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animDock; easing.type: Easing.OutCubic } }

        YohakuGlyph {
            anchors.centerIn: parent
            icon: "power_settings_new"
            size: 22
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
