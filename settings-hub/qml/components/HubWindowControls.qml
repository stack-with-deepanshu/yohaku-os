import QtQuick

Row {
    id: ctrlRow

    required property var targetWindow
    property bool showMinimize: true
    property bool showMaximize: true
    signal closeRequested()

    spacing: 7

    Rectangle {
        visible: ctrlRow.showMinimize
        width: 18
        height: 18
        radius: 9
        color: minMa.containsMouse ? "#FBBF24" : "#F59E0B"
        Text {
            anchors.centerIn: parent
            text: "–"
            font.family: "Sora"
            font.pixelSize: 11
            font.weight: Font.Bold
            color: "#FFFFFF"
        }
        MouseArea {
            id: minMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (ctrlRow.targetWindow) {
                    ctrlRow.targetWindow.showMinimized();
                }
            }
        }
    }

    Rectangle {
        visible: ctrlRow.showMaximize
        width: 18
        height: 18
        radius: 9
        color: maxMa.containsMouse ? "#34D399" : "#10B981"
        Rectangle {
            anchors.centerIn: parent
            width: 7
            height: 7
            radius: 2
            color: "transparent"
            border.width: 1.5
            border.color: "#FFFFFF"
        }
        MouseArea {
            id: maxMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!ctrlRow.targetWindow) return;
                if (ctrlRow.targetWindow.visibility === Window.Maximized) {
                    ctrlRow.targetWindow.showNormal();
                } else {
                    ctrlRow.targetWindow.showMaximized();
                }
            }
        }
    }

    Rectangle {
        width: 18
        height: 18
        radius: 9
        color: clsMa.containsMouse ? "#FB7185" : "#F43F5E"
        Text {
            anchors.centerIn: parent
            text: "×"
            font.family: "Sora"
            font.pixelSize: 11
            font.weight: Font.Bold
            color: "#FFFFFF"
        }
        MouseArea {
            id: clsMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                ctrlRow.closeRequested();
                if (ctrlRow.targetWindow) {
                    ctrlRow.targetWindow.close();
                }
            }
        }
    }
}
