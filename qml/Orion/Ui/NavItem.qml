import QtQuick
Rectangle {
    id: root
    property string icon: ""
    property string text: ""
    property bool active: false
    signal clicked()
    width: parent ? parent.width : 180
    implicitHeight: 34
    radius: Theme.small
    color: active ? Theme.press : ma.containsMouse ? Theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Icon { name: root.icon; size: 17; x: 11; anchors.verticalCenter: parent.verticalCenter; color: root.active ? Theme.accentText : Theme.dim }
    Label { x: 38; width: root.width - 46; anchors.verticalCenter: parent.verticalCenter; text: root.text; font.weight: root.active ? Font.DemiBold : Font.Normal }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
