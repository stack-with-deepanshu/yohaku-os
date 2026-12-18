import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Clean YohakuOS Wallpaper Canvas (Greeting lives centered in LeftRail; System Monitor runs as an interactive widget).
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "yohaku-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: Theme.surface

    Image {
        anchors.fill: parent
        source: Theme.wallpaperPath.startsWith("/") ? ("file://" + Theme.wallpaperPath) : Theme.wallpaperPath
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: Math.max(1280, Math.round((root.modelData.width || 1920) * (root.modelData.devicePixelRatio || 1)))
        sourceSize.height: Math.max(720, Math.round((root.modelData.height || 1080) * (root.modelData.devicePixelRatio || 1)))
        asynchronous: true
        cache: true
        opacity: Theme.isDark ? 0.92 : 0.98
        Behavior on opacity { NumberAnimation { duration: Theme.animEnter } }
    }

    // Subtle atmospheric scrim preserving crisp 4K artwork while ensuring legible glass layers
    Rectangle {
        anchors.fill: parent
        color: Theme.isDark
            ? Theme.colorWithAlpha(Theme.surface, 0.12)
            : Theme.colorWithAlpha(Theme.surface, 0.04)
        Behavior on color { ColorAnimation { duration: Theme.animEnter } }
    }
}
