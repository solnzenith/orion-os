import QtQuick
// Icon, title, description, and any control on the right.
Rectangle {
    id: root
    property string icon: ""
    property string image: ""
    property string title: ""
    property string note: ""
    property bool clickable: false
    default property alias control: slot.data
    signal clicked()
    width: parent ? parent.width : 400
    implicitHeight: Math.max(54, txt.implicitHeight + 22)
    radius: Theme.small
    color: clickable && ma.containsMouse ? Theme.hover : "transparent"
    MouseArea { id: ma; anchors.fill: parent; enabled: root.clickable; hoverEnabled: true; onClicked: root.clicked() }
    Icon { visible: root.icon !== ""; name: root.icon; size: 19; color: Theme.dim; x: 14; anchors.verticalCenter: parent.verticalCenter }
    AppIcon { visible: root.image !== ""; name: root.image; size: 30; x: 10; anchors.verticalCenter: parent.verticalCenter }
    Column {
        id: txt
        anchors.verticalCenter: parent.verticalCenter
        x: root.icon !== "" || root.image !== "" ? 50 : 14
        width: root.width - x - slot.childrenRect.width - 30
        spacing: 2
        Label { width: parent.width; text: root.title; font.weight: Font.Medium }
        Label { width: parent.width; visible: root.note !== ""; text: root.note; dim: true; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3 }
    }
    Item { id: slot; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: childrenRect.width; height: childrenRect.height }
}
