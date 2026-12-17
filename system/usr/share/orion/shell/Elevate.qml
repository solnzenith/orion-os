import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import Orion.Ui

// Orion's "allow this change?" prompt.
Item {
    PolkitAgent { id: agent }
    readonly property var flow: agent.flow
    PanelWindow {
        visible: agent.isActive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "#80080a0f"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "orion-elevate"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        Panel {
            anchors.centerIn: parent
            width: 400; height: col.implicitHeight + 48
            Column {
                id: col
                x: 24; y: 24; width: parent.width - 48; spacing: 12
                Row { spacing: 12
                    Rectangle { width: 40; height: 40; radius: 20; color: Theme.tint(Theme.accent, 0.2); Icon { anchors.centerIn: parent; name: "lock"; size: 20; color: Theme.accentText } }
                    Label { height: 40; text: "Allow this change?"; font.pixelSize: 17; font.weight: Font.DemiBold } }
                Label { width: parent.width; text: flow ? flow.message : ""; dim: true; wrapMode: Text.Wrap; lineHeight: 1.2 }
                Field {
                    id: pw
                    width: parent.width; placeholderText: "Your password"; echoMode: flow && flow.responseVisible ? TextInput.Normal : TextInput.Password
                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                    onAccepted: go()
                    function go() { if (flow) { flow.submit(text); text = "" } }
                    Keys.onEscapePressed: if (flow) flow.cancelAuthenticationRequest()
                }
                Label { visible: text !== ""; width: parent.width; text: flow && flow.failed ? "That password didn't match. Try again." : ""; color: Theme.bad }
                Row { anchors.right: parent.right; spacing: 8
                    Btn { text: "Cancel"; onClicked: if (flow) flow.cancelAuthenticationRequest() }
                    Btn { text: "Allow"; primary: true; onClicked: pw.go() } }
            }
        }
    }
}
