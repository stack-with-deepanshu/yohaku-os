import QtQuick
import "../../services"

/**
 * Custom YohakuOS pill slider (Caelestia + Daylight Mineral / Deep Moss micro-detail).
 */
Item {
    id: root

    property real value: 0.5
    property real from: 0.0
    property real to: 1.0
    property bool enabled: true
    property color accentColor: Theme.primary

    signal moved(real newValue)

    implicitWidth: 180
    implicitHeight: 28

    property real dragValue: 0.0

    readonly property real normValue: {
        const span = Math.max(0.0001, to - from);
        const cur = dragArea.pressed ? dragValue : value;
        return Math.max(0, Math.min(1, (cur - from) / span));
    }

    // Track background
    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        radius: 4
        color: Theme.surfaceHighest

        // Active fill
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(8, parent.width * root.normValue)
            radius: 4
            color: root.enabled ? root.accentColor : Theme.outlineVariant

            Behavior on width {
                enabled: !dragArea.pressed
                NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
            }
        }
    }

    // Hover/drag halo
    Rectangle {
        width: 28
        height: 28
        radius: 14
        x: Math.max(0, Math.min(root.width - width, root.normValue * (root.width - 18) - 5))
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.colorWithAlpha(root.accentColor, (dragArea.containsMouse || dragArea.pressed) ? 0.18 : 0.0)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Pill Handle
    Rectangle {
        id: thumb
        width: dragArea.pressed ? 20 : 18
        height: dragArea.pressed ? 20 : 18
        radius: width / 2
        x: Math.max(0, Math.min(root.width - width, root.normValue * (root.width - width)))
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.surfaceLowest
        border.width: 2.5
        border.color: root.enabled ? root.accentColor : Theme.outline

        Behavior on width { NumberAnimation { duration: 100 } }
        Behavior on height { NumberAnimation { duration: 100 } }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function updateFromX(mx: real): void {
            const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
            const v = root.from + ratio * (root.to - root.from);
            root.dragValue = v;
            root.moved(v);
        }

        onPressed: (mouse) => updateFromX(mouse.x)
        onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x); }
    }
}
