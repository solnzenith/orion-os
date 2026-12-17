import QtQuick
Rectangle {
    id: root
    default property alias content: col.data
    property real pad: 4
    implicitHeight: col.implicitHeight + pad * 2
    implicitWidth: 400
    radius: Theme.radius
    color: Theme.surface
    border.color: Theme.line
    Column { id: col; x: root.pad; y: root.pad; width: root.width - root.pad * 2 }
}
