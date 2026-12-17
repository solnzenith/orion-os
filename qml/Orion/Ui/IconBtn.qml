import QtQuick
import QtQuick.Controls.Basic as C
Rectangle {
    id: root
    property string icon: ""
    property string tip: ""
    property real size: 32
    property real iconSize: 17
    property bool active: false
    property color ink: active ? Theme.accentText : Theme.text
    signal clicked(var mouse)
    implicitWidth: size
    implicitHeight: size
    radius: Math.min(Theme.small, size / 2)
    opacity: enabled ? 1 : 0.35
    color: active ? Theme.tint(Theme.accent, 0.18) : ma.pressed ? Theme.press : ma.containsMouse ? Theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Icon {
        anchors.centerIn: parent
        name: root.icon; size: root.iconSize; color: root.ink
        scale: ma.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: m => root.clicked(m) }
    C.ToolTip {
        visible: ma.containsMouse && root.tip !== ""
        delay: 600
        padding: 7
        contentItem: Label { text: root.tip; font.pixelSize: 12 }
        background: Rectangle { color: Theme.raised; radius: 6; border.color: Theme.line }
    }
}
