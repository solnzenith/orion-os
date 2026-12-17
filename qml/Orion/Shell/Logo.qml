import QtQuick
import Orion.Ui
// Orion's belt: three stars on a diagonal.
Item {
    id: root
    property real size: 20
    property color color: Theme.text
    property bool lit: false
    width: size; height: size
    Repeater {
        model: [[0.2, 0.74, 0.21], [0.5, 0.5, 0.27], [0.8, 0.26, 0.21]]
        Rectangle {
            required property int index
            required property var modelData
            width: root.size * modelData[2]; height: width; radius: width / 2
            x: root.size * modelData[0] - width / 2; y: root.size * modelData[1] - height / 2
            color: root.lit || index === 1 ? Theme.accent : root.color
            Behavior on color { ColorAnimation { duration: Theme.normal } }
        }
    }
}
