import QtQuick
import QtQuick.Controls.Basic as C
// items: [{text, icon, danger, enabled, run}] - an item with no text is a separator.
C.Popup {
    id: root
    property var items: []
    function show(x0, y0) {
        x = Math.max(6, Math.min(parent.width - width - 6, x0))
        y = Math.max(6, Math.min(parent.height - implicitHeight - 6, y0))
        open()
    }
    padding: 5
    width: 216
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
        NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: Theme.fast; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
    background: Item {
        Shadow { radius: 10; spread: 12 }
        Rectangle { anchors.fill: parent; radius: 10; color: Theme.raised; border.color: Theme.edge }
    }
    contentItem: Column {
        Repeater {
            model: root.items
            Item {
                id: it
                required property var modelData
                readonly property bool sep: !modelData.text
                readonly property bool can: modelData.enabled === undefined || modelData.enabled
                width: parent ? parent.width : 0; height: sep ? 9 : 32
                Rectangle { visible: it.sep; anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.line }
                Rectangle {
                    visible: !it.sep
                    anchors.fill: parent; radius: 6
                    opacity: it.can ? 1 : 0.4
                    color: hm.containsMouse && it.can ? Theme.hover : "transparent"
                    Icon { visible: !!it.modelData.icon; name: it.modelData.icon || ""; size: 16; x: 9; anchors.verticalCenter: parent.verticalCenter; color: it.modelData.danger ? Theme.bad : Theme.dim }
                    Label { x: 34; width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter; text: it.modelData.text || ""; color: it.modelData.danger ? Theme.bad : Theme.text }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; enabled: it.can && !it.sep; onClicked: { const f = it.modelData.run; root.close(); f() } }
                }
            }
        }
    }
}
