import QtQuick
import "../../services"

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    signal toggled(bool checked)

    implicitWidth: 46
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: root.checked ? Theme.primary : Theme.surfaceHighest
        border.width: root.checked ? 0 : 1
        border.color: Theme.outlineVariant

        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Rectangle {
            width: 20
            height: 20
            radius: 10
            y: 3
            x: root.checked ? (parent.width - width - 3) : 3
            color: root.checked ? Theme.fgOnPrimary : Theme.surfaceLowest

            Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
