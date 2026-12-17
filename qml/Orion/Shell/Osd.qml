import QtQuick
import Orion.Ui
Panel {
    id: root
    property string icon: "volume"
    property real value: 0
    property bool shown: false
    width: 230; height: 46; radius: 23
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
    function flash(i, v) { icon = i; value = v; shown = true; t.restart() }
    Timer { id: t; interval: 1300; onTriggered: root.shown = false }
    Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: root.icon; size: 18 }
    Meter { x: 50; width: 120; anchors.verticalCenter: parent.verticalCenter; value: root.value }
    Label { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: Math.round(root.value * 100); font.pixelSize: 12 }
}
