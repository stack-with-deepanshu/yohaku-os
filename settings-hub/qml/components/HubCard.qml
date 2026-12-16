import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    default property alias content: bodyCol.data
    property string title: ""
    property string subtitle: ""

    readonly property var pal: hub.palette
    Layout.fillWidth: true
    implicitHeight: innerCol.implicitHeight + 36
    radius: 16
    color: pal.surfaceLowest || "#FFFFFF"
    border.width: 1
    border.color: pal.outlineVariant || "#BECABC"

    ColumnLayout {
        id: innerCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 18
        spacing: 12

        Column {
            visible: root.title !== ""
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: root.title
                font.family: "Ubuntu Sans"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: pal.onSurface || "#181C1B"
            }
            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                font.family: "Sora"
                font.pixelSize: 12
                color: pal.onSurfaceVariant || "#3F493F"
            }
        }

        ColumnLayout {
            id: bodyCol
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
