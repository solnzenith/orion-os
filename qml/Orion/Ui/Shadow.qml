import QtQuick
// Stacked translucent outlines: a soft shadow with no blur pass, so weak GPUs stay cool.
Item {
    id: root
    property real radius: Theme.radius
    property int spread: 18
    property real strength: Theme.dark ? 0.030 : 0.013
    anchors.fill: parent
    z: -1
    Repeater {
        model: 9
        Rectangle {
            readonly property real g: (index + 1) * root.spread / 9
            x: -g; y: -g + 6
            width: root.width + g * 2; height: root.height + g * 2
            radius: root.radius + g
            color: Qt.rgba(0, 0, 0, root.strength)
        }
    }
}
