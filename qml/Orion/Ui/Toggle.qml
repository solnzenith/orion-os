import QtQuick
Rectangle {
    id: root
    property bool on: false
    signal toggled(bool value)
    implicitWidth: 42
    implicitHeight: 24
    radius: 12
    opacity: enabled ? 1 : 0.4
    color: on ? Theme.accent : Theme.press
    border.width: activeFocus ? 2 : (on ? 0 : 1)
    border.color: activeFocus ? Theme.text : Theme.edge
    activeFocusOnTab: true
    Keys.onSpacePressed: toggled(!on)
    Accessible.role: Accessible.CheckBox
    Accessible.checked: on
    Behavior on color { ColorAnimation { duration: Theme.normal } }
    Rectangle {
        y: 4
        x: root.on ? root.width - width - 4 : 4
        width: ma.pressed ? 20 : 16; height: 16; radius: 8
        color: root.on ? Theme.accentInk : Theme.dim
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
        Behavior on width { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.on) }
}
