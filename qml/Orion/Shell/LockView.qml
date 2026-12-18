import QtQuick
import Orion.Ui
// Shared by the lock screen and the sign-in screen.
Item {
    id: root
    property date now: new Date()
    property string user: ""
    property string message: ""
    property bool busy: false
    property bool entry: false
    property bool peek: false
    signal submit(string password)
    signal power(string action)
    function fail(text) { message = text; pw.text = ""; peek = false; shake.restart(); pw.forceActiveFocus() }
    function reveal() { entry = true; pw.forceActiveFocus() }

    Wallpaper { anchors.fill: parent }
    Rectangle { anchors.fill: parent; color: "#05070b"; opacity: root.entry ? 0.55 : 0.18; Behavior on opacity { NumberAnimation { duration: Theme.slow } } }
    MouseArea { anchors.fill: parent; onClicked: root.reveal() }
    Keys.onPressed: e => { if (!entry) { reveal(); if (e.text && e.text.charCodeAt(0) > 31) pw.text = e.text; e.accepted = true } }
    focus: true

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.entry ? parent.height * 0.1 : parent.height * 0.2
        scale: root.entry ? 0.72 : 1
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(root.now, "dddd, d MMMM"); color: "#e6ffffff"; font.pixelSize: 19; font.weight: Font.Medium }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.clock(root.now); color: "#ffffff"; font.pixelSize: 108; font.weight: Font.DemiBold }
    }
    Column {
        id: form
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.5 + (root.entry ? 0 : 40)
        spacing: 14
        opacity: root.entry ? 1 : 0
        enabled: root.entry
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Rectangle { width: 84; height: 84; radius: 42; color: Theme.accent; anchors.horizontalCenter: parent.horizontalCenter
            Label { anchors.centerIn: parent; text: (root.user || "O").charAt(0).toUpperCase(); color: Theme.accentInk; font.pixelSize: 36; font.weight: Font.DemiBold } }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: root.user; color: "#ffffff"; font.pixelSize: 19; font.weight: Font.DemiBold }
        Item {
            id: box
            width: 272; height: 42; anchors.horizontalCenter: parent.horizontalCenter
            SequentialAnimation {
                id: shake
                loops: 3
                NumberAnimation { target: pwBox; property: "x"; to: 9; duration: 45 }
                NumberAnimation { target: pwBox; property: "x"; to: -9; duration: 70 }
                NumberAnimation { target: pwBox; property: "x"; to: 0; duration: 45 }
            }
            Rectangle {
                id: pwBox
                width: parent.width; height: 42; radius: 21
                color: "#33ffffff"; border.color: pw.activeFocus ? "#99ffffff" : "#40ffffff"
                TextInput {
                    id: pw
                    anchors { fill: parent; leftMargin: 18; rightMargin: 80 }
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: root.peek ? TextInput.Normal : TextInput.Password; onTextChanged: if (!text) root.peek = false; color: "#ffffff"; font.pixelSize: 15; font.family: Theme.font; clip: true
                    enabled: !root.busy
                    onAccepted: { root.peek = false; root.submit(text) }
                    Keys.onEscapePressed: { text = ""; root.entry = false; root.forceActiveFocus() }
                    Label { visible: !pw.text; anchors.verticalCenter: parent.verticalCenter; text: "Password"; color: "#b3ffffff"; font.pixelSize: 14 }
                }
                IconBtn { visible: pw.text !== "" && !root.busy; size: 32; iconSize: 17; radius: 16; anchors { right: parent.right; rightMargin: 42; verticalCenter: parent.verticalCenter } icon: root.peek ? "eyeoff" : "eye"; tip: root.peek ? "Hide password" : "Show password"; ink: "#ffffff"; onClicked: { root.peek = !root.peek; pw.forceActiveFocus() } }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; width: 32; height: 32; radius: 16; anchors.verticalCenter: parent.verticalCenter; color: pw.text ? Theme.accent : "transparent"
                    Icon { visible: !root.busy; anchors.centerIn: parent; name: "right"; size: 16; color: pw.text ? Theme.accentInk : "#ffffff" }
                    Spinner { visible: root.busy; anchors.centerIn: parent; size: 18; color: "#ffffff" }
                    MouseArea { anchors.fill: parent; onClicked: { root.peek = false; root.submit(pw.text) } } }
            }
        }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; color: "#ffffff"; height: 20 }
    }
    Label { visible: !root.entry; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 60; text: "Click or press any key"; color: "#b3ffffff" }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
        spacing: 6
        Repeater { model: [["sleep", "Sleep", "sleep"], ["restart", "Restart", "restart"], ["shutdown", "Shut down", "power"]]
            IconBtn { required property var modelData; size: 40; iconSize: 19; icon: modelData[2]; tip: modelData[1]; ink: "#ffffff"; onClicked: root.power(modelData[0]) } }
    }
}
