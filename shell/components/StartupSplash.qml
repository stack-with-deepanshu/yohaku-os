import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Apple-inspired monochrome Yohaku Fuji reveal curtain on login, auto-disposed once finished.
PanelWindow {
    id: splash

    required property var screenData
    screen: screenData
    signal finished()

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "yohaku-startup-splash"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property real curtainOpacity: 1.0
    property real logoScale: 0.90
    property real barProgress: 0.0

    SequentialAnimation {
        running: true
        ParallelAnimation {
            NumberAnimation {
                target: splash
                property: "logoScale"
                to: 1.0
                duration: 420
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: splash
                property: "barProgress"
                to: 1.0
                duration: 620
                easing.type: Easing.InOutCubic
            }
        }
        PauseAnimation { duration: 110 }
        NumberAnimation {
            target: splash
            property: "curtainOpacity"
            to: 0.0
            duration: 340
            easing.type: Easing.OutCubic
        }
        ScriptAction {
            script: splash.finished()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.background
        opacity: splash.curtainOpacity

        Column {
            anchors.centerIn: parent
            spacing: 22
            scale: splash.logoScale

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 84
                height: 84
                source: Theme.brandMonoSplash
                sourceSize: Qt.size(168, 168)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 124
                height: 3
                radius: 2
                color: Theme.colorWithAlpha(Theme.fgOnSurface, 0.16)
                clip: true

                Rectangle {
                    width: parent.width * splash.barProgress
                    height: parent.height
                    radius: 2
                    color: Theme.fgOnSurface
                }
            }
        }
    }
}
