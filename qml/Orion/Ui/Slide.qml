import QtQuick
Item {
    id: root
    property real value: 0
    property real from: 0
    property real to: 1
    signal moved(real value)
    implicitHeight: 24
    implicitWidth: 160
    readonly property real t: Math.max(0, Math.min(1, (value - from) / (to - from)))
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 6; radius: 3
        color: Theme.press
        Rectangle { width: knob.x + knob.width / 2; height: parent.height; radius: 3; color: Theme.accent }
    }
    Rectangle {
        id: knob
        width: 18; height: 18; radius: 9
        anchors.verticalCenter: parent.verticalCenter
        x: root.t * (root.width - width)
        color: Theme.dark ? "#f4f5f7" : "#ffffff"
        border.color: Theme.edge
        scale: ma.pressed ? 1.15 : ma.containsMouse ? 1.07 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        function set(mx) { root.moved(root.from + Math.max(0, Math.min(1, (mx - 9) / (root.width - 18))) * (root.to - root.from)) }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x) }
        onWheel: w => root.moved(Math.max(root.from, Math.min(root.to, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05) * (root.to - root.from))))
    }
}
