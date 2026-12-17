import QtQuick
Rectangle {
    id: root
    property real value: 0          // 0..1, or below 0 for "working, no estimate"
    property color fill: Theme.accent
    implicitHeight: 6
    implicitWidth: 160
    radius: height / 2
    color: Theme.press
    clip: true
    Rectangle {
        id: f
        height: parent.height; radius: root.radius; color: root.fill
        width: root.value < 0 ? root.width * 0.3 : root.width * Math.min(1, root.value)
        Behavior on width { enabled: root.value >= 0; NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        SequentialAnimation on x {
            running: root.value < 0 && root.visible
            loops: Animation.Infinite
            onRunningChanged: if (!running) f.x = 0
            NumberAnimation { from: -root.width * 0.3; to: root.width; duration: 1300; easing.type: Easing.InOutQuad }
        }
    }
}
