import QtQuick
import Orion.Core
import Orion.Ui
import Orion.Shell
AppWindow {
    id: win
    width: 640; height: 470; appTitle: "Welcome"; showTitle: false
    Column {
        anchors.centerIn: parent; anchors.verticalCenterOffset: -24; spacing: 16; width: 500
        Logo { size: 76; anchors.horizontalCenter: parent.horizontalCenter
            SequentialAnimation on scale { NumberAnimation { from: 0.6; to: 1; duration: 600; easing.type: Easing.OutBack } } }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Welcome to Orion"; font.pixelSize: 30; font.weight: Font.Bold }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.35; font.pixelSize: 14; dim: true; text: "You're running Orion from the USB drive. Look around: nothing on this PC changes until you install it." }
        Item { width: 1; height: 4 }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
            Btn { text: "Look around first"; implicitHeight: 40; onClicked: win.close() }
            Btn { text: "Install Orion"; primary: true; implicitHeight: 40; onClicked: { Sys.launch(["orion-install-os"]); win.close() } } }
    }
    Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 } dim: true; font.pixelSize: 12; text: "Press the Windows key for Start. If the screen locks, the password is: live" }
}
