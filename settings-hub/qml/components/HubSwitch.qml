import QtQuick

Item {
    id: root
    property bool checked: false
    signal toggled(bool checked)

    readonly property var pal: hub.palette
    implicitWidth: 46
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: root.checked ? (pal.primary || "#00652C") : (pal.surfaceHighest || "#E0E3E1")
        border.width: root.checked ? 0 : 1
        border.color: pal.outlineVariant || "#BECABC"

        Rectangle {
            width: 20; height: 20; radius: 10
            y: 3
            x: root.checked ? (parent.width - width - 3) : 3
            color: root.checked ? (pal.onPrimary || "#FFFFFF") : (pal.surfaceLowest || "#FFFFFF")
            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
