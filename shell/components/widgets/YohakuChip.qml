import QtQuick
import "../../services"

Rectangle {
    id: root

    property string iconName: ""
    property string text: ""
    property bool active: false
    property color backgroundColor: active ? Theme.primary : Theme.surfaceVariant
    property color foregroundColor: active ? Theme.fgOnPrimary : Theme.fgOnSurfaceVariant

    signal clicked()

    implicitWidth: row.implicitWidth + 22
    implicitHeight: 28
    radius: Theme.radiusPill
    color: mouseArea.containsMouse && !active ? Theme.surfaceHighest : backgroundColor

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        YohakuGlyph {
            visible: root.iconName !== ""
            icon: root.iconName
            size: 15
            color: root.foregroundColor
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.text !== ""
            text: root.text
            font.family: Theme.fontUi
            font.pixelSize: 11
            font.weight: Font.Medium
            color: root.foregroundColor
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
