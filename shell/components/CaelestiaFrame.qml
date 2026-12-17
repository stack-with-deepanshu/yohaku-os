import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Seamless Caelestia-style single outer frame (Right + Bottom bezels + 4 smooth curved inner viewport corners).
// All visual frame surfaces use ExclusionMode.Ignore so they anchor to exact monitor edges with zero overlaps or gaps.
// Four invisible click-through EdgeReserve surfaces reserve usable workspace area (m->w) independently.
Scope {
    id: frameScope
    required property var modelData

    readonly property int topThickness: 36
    readonly property int leftThickness: Theme.leftRailWidth
    readonly property int edgeThickness: 8
    readonly property int innerRadius: 18

    // Invisible click-through work-area reservers (so tiled/maximized windows stay inside the Caelestia frame & above Dock)
    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-reserve-top"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: frameScope.topThickness
        anchors { top: true }
        implicitWidth: 1
        implicitHeight: frameScope.topThickness
        mask: Region {}
        color: "transparent"
    }

    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-reserve-left"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: frameScope.leftThickness
        anchors { left: true }
        implicitWidth: frameScope.leftThickness
        implicitHeight: 1
        mask: Region {}
        color: "transparent"
    }

    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-reserve-right"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: frameScope.edgeThickness
        anchors { right: true }
        implicitWidth: frameScope.edgeThickness
        implicitHeight: 1
        mask: Region {}
        color: "transparent"
    }

    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-reserve-bottom"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: (Theme.dockPosition === "bottom" && !Theme.dockAutoHide) ? (Theme.dockIconSize + 26) : frameScope.edgeThickness
        anchors { bottom: true }
        implicitWidth: 1
        implicitHeight: (Theme.dockPosition === "bottom" && !Theme.dockAutoHide) ? (Theme.dockIconSize + 26) : frameScope.edgeThickness
        mask: Region {}
        color: "transparent"
    }

    // Right vertical bezel (pixel-locked to monitor right edge)
    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-frame-right"
        exclusionMode: ExclusionMode.Ignore

        anchors {
            right: true
            top: true
            bottom: true
        }
        margins {
            top: frameScope.topThickness
            bottom: frameScope.edgeThickness
        }
        implicitWidth: frameScope.edgeThickness
        color: Theme.surfaceLow

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: frameScope.innerRadius
            anchors.bottomMargin: frameScope.innerRadius
            width: 1
            color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
        }
    }

    // Bottom horizontal bezel (pixel-locked to monitor bottom edge)
    PanelWindow {
        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-frame-bottom"
        exclusionMode: ExclusionMode.Ignore

        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: frameScope.edgeThickness
        color: Theme.surfaceLow

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: frameScope.leftThickness + frameScope.innerRadius
            anchors.rightMargin: frameScope.edgeThickness + frameScope.innerRadius
            height: 1
            color: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)
        }
    }

    // Smooth curved inner viewport corner fillets (100% click-through)
    component CornerFillet : PanelWindow {
        required property string corner // "tl", "tr", "bl", "br"

        screen: frameScope.modelData
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-frame-corner-" + corner
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        color: "transparent"

        implicitWidth: frameScope.innerRadius
        implicitHeight: frameScope.innerRadius

        anchors {
            top: corner === "tl" || corner === "tr"
            bottom: corner === "bl" || corner === "br"
            left: corner === "tl" || corner === "bl"
            right: corner === "tr" || corner === "br"
        }
        margins {
            top: (corner === "tl" || corner === "tr") ? frameScope.topThickness : 0
            bottom: (corner === "bl" || corner === "br") ? frameScope.edgeThickness : 0
            left: (corner === "tl" || corner === "bl") ? frameScope.leftThickness : 0
            right: (corner === "tr" || corner === "br") ? frameScope.edgeThickness : 0
        }

        Canvas {
            id: filletCanvas
            anchors.fill: parent

            readonly property color fillCol: Theme.surfaceLow
            readonly property color lineCol: Theme.colorWithAlpha(Theme.outlineVariant, 0.35)

            onFillColChanged: requestPaint()
            onLineColChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const s = frameScope.innerRadius;
                ctx.reset();
                ctx.fillStyle = fillCol.toString();
                ctx.strokeStyle = lineCol.toString();
                ctx.lineWidth = 1;

                ctx.beginPath();
                if (corner === "tl") {
                    ctx.moveTo(0, 0);
                    ctx.lineTo(s, 0);
                    ctx.arc(s, s, s, -Math.PI / 2, Math.PI, true);
                } else if (corner === "tr") {
                    ctx.moveTo(s, 0);
                    ctx.lineTo(0, 0);
                    ctx.arc(0, s, s, -Math.PI / 2, 0, false);
                } else if (corner === "bl") {
                    ctx.moveTo(0, s);
                    ctx.lineTo(0, 0);
                    ctx.arc(s, 0, s, Math.PI, Math.PI / 2, true);
                } else {
                    ctx.moveTo(s, s);
                    ctx.lineTo(s, 0);
                    ctx.arc(0, 0, s, 0, Math.PI / 2, false);
                }
                ctx.closePath();
                ctx.fill();

                ctx.beginPath();
                if (corner === "tl") {
                    ctx.arc(s, s, s - 0.5, -Math.PI / 2, Math.PI, true);
                } else if (corner === "tr") {
                    ctx.arc(0, s, s - 0.5, -Math.PI / 2, 0, false);
                } else if (corner === "bl") {
                    ctx.arc(s, 0, s - 0.5, Math.PI, Math.PI / 2, true);
                } else {
                    ctx.arc(0, 0, s - 0.5, 0, Math.PI / 2, false);
                }
                ctx.stroke();
            }
        }
    }

    CornerFillet { corner: "tl" }
    CornerFillet { corner: "tr" }
    CornerFillet { corner: "br" }
}
