import QtQuick
import Orion.Ui
Rectangle {
    id: root
    property var st
    color: "#b3080a0f"
    focus: true
    property int sel: 3
    readonly property var acts: [["lock", "Lock", "lock"], ["sleep", "Sleep", "sleep"], ["logout", "Sign out", "logout"], ["shutdown", "Shut down", "power"], ["restart", "Restart", "restart"]]
    function go(i) { st.panel = ""; st.session(acts[i][0]) }
    function reset() { sel = 3; forceActiveFocus() }
    Keys.onEscapePressed: st.panel = ""
    Keys.onLeftPressed: sel = (sel + 4) % 5
    Keys.onRightPressed: sel = (sel + 1) % 5
    Keys.onReturnPressed: go(sel)
    MouseArea { anchors.fill: parent; onClicked: st.panel = "" }
    Row {
        anchors.centerIn: parent; spacing: 26
        Repeater {
            model: root.acts
            Column {
                id: c
                required property int index
                required property var modelData
                spacing: 12
                Rectangle {
                    width: 76; height: 76; radius: 38
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: root.sel === c.index ? Theme.accent : "#26ffffff"
                    scale: root.sel === c.index ? 1.06 : 1
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
                    Icon { anchors.centerIn: parent; name: c.modelData[2]; size: 28; color: root.sel === c.index ? Theme.accentInk : "#ffffff" }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.sel = c.index; onClicked: root.go(c.index) }
                }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: c.modelData[1]; color: "#ffffff"; width: 96; horizontalAlignment: Text.AlignHCenter }
            }
        }
    }
}
