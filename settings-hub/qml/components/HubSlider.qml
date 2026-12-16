import QtQuick

Item {
    id: root
    property real value: 0.5
    property real from: 0.0
    property real to: 1.0
    property real stepSize: 0.0
    signal valueCommitted(real val)

    readonly property var pal: hub.palette
    implicitWidth: 220
    implicitHeight: 28

    readonly property real norm: {
        const span = Math.max(0.0001, to - from);
        return Math.max(0, Math.min(1, (value - from) / span));
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        radius: 4
        color: pal.surfaceHighest || "#E0E3E1"

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(8, parent.width * root.norm)
            radius: 4
            color: pal.primary || "#00652C"
        }
    }

    Rectangle {
        width: 18; height: 18; radius: 9
        x: Math.max(0, Math.min(root.width - width, root.norm * (root.width - width)))
        anchors.verticalCenter: parent.verticalCenter
        color: pal.surfaceLowest || "#FFFFFF"
        border.width: 2.5
        border.color: pal.primary || "#00652C"
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function setFromMouse(mx) {
            const ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
            let v = root.from + ratio * (root.to - root.from);
            if (root.stepSize > 0) {
                v = Math.round(v / root.stepSize) * root.stepSize;
            }
            root.value = v;
        }
        onPressed: (m) => setFromMouse(m.x)
        onPositionChanged: (m) => { if (pressed) setFromMouse(m.x); }
        onReleased: root.valueCommitted(root.value)
    }
}
