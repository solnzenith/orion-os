import QtQuick
import QtQuick.Controls.Basic as C
Flickable {
    id: root
    default property alias content: inner.data
    property real pad: 0
    contentWidth: width
    contentHeight: inner.childrenRect.height + pad * 2
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Item { id: inner; x: root.pad; y: root.pad; width: root.width - root.pad * 2; height: childrenRect.height }
    C.ScrollBar.vertical: C.ScrollBar {
        id: sb
        policy: root.contentHeight > root.height + 1 ? C.ScrollBar.AlwaysOn : C.ScrollBar.AlwaysOff
        width: 9
        contentItem: Rectangle {
            radius: 4; color: Theme.faint
            opacity: sb.pressed ? 0.9 : sb.hovered ? 0.65 : 0.35
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }
    }
}
