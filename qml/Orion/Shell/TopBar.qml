import QtQuick
import Orion.Ui
Rectangle {
    id: root
    property var st
    height: 30
    color: Theme.dark ? "#c414161b" : "#d9f6f7f9"

    component Cell: Rectangle {
        id: cell
        property bool active: false
        property alias hovered: cm.containsMouse
        default property alias content: inner.data
        signal clicked(var mouse)
        signal wheel(real dy)
        height: 24; radius: 7
        width: inner.childrenRect.width + 16
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: active ? Theme.press : cm.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Item { id: inner; x: 8; height: parent.height; width: childrenRect.width }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => cell.clicked(m); onWheel: w => cell.wheel(w.angleDelta.y) }
    }

    Row {
        x: 6; height: parent.height; spacing: 2
        Cell { active: st.panel === "system"; onClicked: st.toggle("system"); Logo { size: 17; anchors.verticalCenter: parent.verticalCenter; lit: st.panel === "system" } }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 4
            width: Math.min(implicitWidth, root.width * 0.35)
            text: st.activeTitle || "Orion"
            font.weight: Font.DemiBold
        }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 6
        height: parent.height; spacing: 2
        Repeater {
            model: st.tray
            Cell {
                required property var modelData
                onClicked: m => st.clickTray(modelData, m.button)
                AppIcon { name: modelData.icon; size: 16; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Cell {
            active: st.panel === "control"
            onClicked: st.toggle("control")
            onWheel: dy => st.setVolume(Math.max(0, Math.min(1, st.volume + (dy > 0 ? 0.05 : -0.05))))
            Row {
                spacing: 11; anchors.verticalCenter: parent.verticalCenter
                Icon { name: st.netIcon; size: 16; opacity: st.wired || st.ssid ? 1 : 0.5; anchors.verticalCenter: parent.verticalCenter }
                Icon { name: st.volIcon; size: 16; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    visible: st.hasBattery; spacing: 5; anchors.verticalCenter: parent.verticalCenter
                    Item {
                        width: 23; height: 11; anchors.verticalCenter: parent.verticalCenter
                        Rectangle { width: 20; height: 11; radius: 3.5; color: "transparent"; border.color: Theme.dim
                            Rectangle { x: 2; y: 2; height: 7; width: Math.max(2, 16 * st.battery); radius: 2; color: st.charging ? Theme.good : st.battery < 0.15 ? Theme.bad : Theme.text } }
                        Rectangle { x: 21; y: 3.5; width: 2; height: 4; radius: 1; color: Theme.dim }
                    }
                    Label { text: Math.round(st.battery * 100) + "%"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
        Cell {
            active: st.panel === "calendar"
            onClicked: st.toggle("calendar")
            Row {
                spacing: 8; anchors.verticalCenter: parent.verticalCenter
                Label { text: Qt.formatDate(st.now, "ddd d MMM"); anchors.verticalCenter: parent.verticalCenter }
                Label { text: Qt.formatTime(st.now, Theme.s.clock24 ? "HH:mm" : "h:mm AP"); font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                Rectangle { visible: st.notes.length > 0; width: 7; height: 7; radius: 4; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
