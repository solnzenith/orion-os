import QtQuick
Rectangle {
    id: root
    property var options: []
    property int index: 0
    property real cell: 92
    signal picked(int i)
    implicitWidth: cell * options.length + 6
    implicitHeight: 34
    radius: Theme.small
    color: Theme.hover
    Rectangle {
        x: 3 + root.index * root.cell; y: 3; width: root.cell; height: 28; radius: 6
        color: Theme.dark ? "#3a3f4a" : "#ffffff"; border.color: Theme.line
        Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    }
    Row {
        x: 3; y: 3
        Repeater {
            model: root.options
            Item {
                required property int index
                required property var modelData
                width: root.cell; height: 28
                Label { anchors.centerIn: parent; text: modelData; font.weight: index === root.index ? Font.DemiBold : Font.Normal; color: index === root.index ? Theme.text : Theme.dim }
                MouseArea { anchors.fill: parent; onClicked: root.picked(index) }
            }
        }
    }
}
