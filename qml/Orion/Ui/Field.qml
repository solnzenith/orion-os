import QtQuick
import QtQuick.Controls.Basic as C
C.TextField {
    id: root
    property string icon: ""
    implicitHeight: 34
    leftPadding: icon ? 34 : 12
    rightPadding: 12
    color: Theme.text
    placeholderTextColor: Theme.faint
    font.family: Theme.font
    font.pixelSize: 13
    selectionColor: Theme.tint(Theme.accent, 0.45)
    selectedTextColor: Theme.text
    selectByMouse: true
    verticalAlignment: TextInput.AlignVCenter
    background: Rectangle {
        radius: Theme.small
        color: Theme.field
        border.width: root.activeFocus ? 2 : 1
        border.color: root.activeFocus ? Theme.accent : Theme.edge
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }
    Icon { visible: root.icon !== ""; name: root.icon; size: 16; color: Theme.dim; x: 11; anchors.verticalCenter: parent.verticalCenter }
}
