import QtQuick

Rectangle {
    id: root
    property string text: ""
    property bool active: false
    signal clicked()

    readonly property var pal: hub.palette

    implicitWidth: lbl.implicitWidth + 24
    implicitHeight: 30
    radius: 9999
    color: active ? (pal.primary || "#00652C")
                  : (ma.containsMouse ? (pal.surfaceHighest || "#E0E3E1") : (pal.surfaceContainer || "#EBEFED"))
    border.width: active ? 0 : 1
    border.color: pal.outlineVariant || "#BECABC"

    Text {
        id: lbl
        anchors.centerIn: parent
        text: root.text
        font.family: "Sora"
        font.pixelSize: 12
        font.weight: Font.Medium
        color: root.active ? (pal.onPrimary || "#FFFFFF") : (pal.onSurface || "#181C1B")
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
