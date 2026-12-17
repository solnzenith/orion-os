import QtQuick
import QtQuick.Controls.Basic as C
C.Popup {
    id: root
    property string title: ""
    property string body: ""
    property string okText: "OK"
    property string cancelText: "Cancel"
    property bool danger: false
    property bool ask: false
    property bool secret: false
    property alias value: input.text
    default property alias extra: slot.data
    signal accepted(string value)
    function go() { accepted(input.text); close() }
    parent: C.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    width: 380
    padding: 22
    onOpened: if (ask) { input.forceActiveFocus(); input.selectAll() }
    onClosed: if (secret) input.text = ""
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.normal }
        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
    C.Overlay.modal: Rectangle { color: "#66000000"; radius: 12 }
    background: Rectangle { radius: 14; color: Theme.surface; border.color: Theme.edge }
    contentItem: Column {
        spacing: 12
        Label { width: parent.width; text: root.title; font.pixelSize: 17; font.weight: Font.DemiBold; wrapMode: Text.Wrap }
        Label { width: parent.width; visible: root.body !== ""; text: root.body; dim: true; wrapMode: Text.Wrap; lineHeight: 1.25 }
        Field { id: input; visible: root.ask; width: parent.width; echoMode: root.secret ? TextInput.Password : TextInput.Normal; onAccepted: root.go() }
        Column { id: slot; width: parent.width }
        Row {
            anchors.right: parent.right
            spacing: 8
            Btn { visible: root.cancelText !== ""; text: root.cancelText; onClicked: root.close() }
            Btn { text: root.okText; primary: !root.danger; danger: root.danger; onClicked: root.go() }
        }
    }
}
