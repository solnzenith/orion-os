import QtQuick
import Orion.Core
import Orion.Ui
Panel {
    id: root
    property var st
    width: 230; height: col.implicitHeight + 12
    radius: 12
    function reset() {}
    Column {
        id: col
        x: 6; y: 6; width: parent.width - 12
        Repeater {
            model: [
                { t: "About this computer", i: "info", f: () => Sys.launch(["orion-app", "settings", "about"]) }, {},
                { t: "Settings", i: "gear", f: () => Sys.launch(["orion-app", "settings"]) },
                { t: "Orion Store", i: "bag", f: () => Sys.launch(["orion-app", "store"]) },
                { t: "Task Manager", i: "chart", f: () => Sys.launch(["orion-app", "monitor"]) }, {},
                { t: "Lock", i: "lock", f: () => st.session("lock") },
                { t: "Sleep", i: "sleep", f: () => st.session("sleep") },
                { t: "Restart or shut down", i: "power", f: () => st.panel = "power" }
            ]
            Item {
                id: it
                required property var modelData
                width: col.width; height: modelData.t ? 32 : 9
                Rectangle { visible: !it.modelData.t; anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Theme.line }
                Rectangle { visible: !!it.modelData.t; anchors.fill: parent; radius: 7; color: im.containsMouse ? Theme.hover : "transparent"
                    Icon { x: 10; name: it.modelData.i || ""; size: 16; color: Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                    Label { x: 36; text: it.modelData.t || ""; anchors.verticalCenter: parent.verticalCenter }
                    MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; onClicked: { st.panel = ""; it.modelData.f() } } }
            }
        }
    }
}
