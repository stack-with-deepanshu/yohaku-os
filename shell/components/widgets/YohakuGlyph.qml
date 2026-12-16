import QtQuick
import "../../services"

/**
 * Renders Material Symbols Outlined glyphs with graceful font support.
 */
Text {
    id: root

    property string icon: ""
    property int size: 18

    text: icon
    font.family: Theme.fontIcons
    font.pixelSize: size
    color: Theme.fgOnSurface
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
