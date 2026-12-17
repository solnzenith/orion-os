import QtQuick
Item {
    id: root
    default property alias content: box.data
    property real radius: 16
    property color color: Theme.glass
    Shadow { radius: root.radius }
    Rectangle { id: box; anchors.fill: parent; radius: root.radius; color: root.color; border.color: Theme.edge }
}
