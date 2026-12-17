import QtQuick
import Orion.Core
import Orion.Ui
import Orion.Shell
// From the USB drive: look around or install. After installing: three quick choices, shown once.
AppWindow {
    id: win
    width: 660; height: 500; appTitle: "Welcome"; showTitle: false
    readonly property bool trial: Sys.exists("/run/live/medium") || Sys.args[0] === "trial"
    property int step: 0
    function finish() { Sys.write("~/.config/orion/welcomed", "yes\n"); win.close() }

    component Step: Column {
        property int at: 0
        readonly property bool here: win.step === at
        anchors.centerIn: parent; anchors.verticalCenterOffset: -24; anchors.horizontalCenterOffset: here ? 0 : at > win.step ? 70 : -70
        width: 520; spacing: 16
        opacity: here ? 1 : 0; visible: opacity > 0; enabled: here
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
    }
    component Title: Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 28; font.weight: Font.Bold }
    component Text2: Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.35; font.pixelSize: 14; dim: true }

    Step { at: 0
        Logo { size: 80; anchors.horizontalCenter: parent.horizontalCenter; NumberAnimation on scale { from: 0.6; to: 1; duration: Theme.motion ? 620 : 0; easing.type: Easing.OutBack } }
        Title { text: "Welcome to Orion" }
        Text2 { text: win.trial ? "You're running Orion from the USB drive. Look around: nothing on this PC changes until you install it." : "Your PC is ready. Two quick choices and you're done." }
        Item { width: 1; height: 4 }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
            Btn { visible: win.trial; text: "Look around first"; implicitHeight: 40; onClicked: win.close() }
            Btn { text: win.trial ? "Install Orion" : "Start"; primary: true; implicitHeight: 40; onClicked: if (win.trial) { Sys.launch(["orion-install-os"]); win.close() } else win.step = 1 } }
    }
    Step { at: 1
        Title { text: "Pick your look" }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 16
            Repeater { model: [["Light", false, "dawn.jpg"], ["Dark", true, "belt.jpg"]]
                Column { id: th; required property var modelData; spacing: 8
                    Rectangle { width: 210; height: 126; radius: 13; color: "transparent"; border.width: Theme.dark === th.modelData[1] ? 3 : 1; border.color: Theme.dark === th.modelData[1] ? Theme.accent : Theme.edge
                        Image { anchors.fill: parent; anchors.margins: 6; source: Sys.fileUrl("/usr/share/orion/wallpapers/" + th.modelData[2]); sourceSize.width: 400; fillMode: Image.PreserveAspectCrop }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sys.setSetting("dark", th.modelData[1]); Sys.setSetting("wallpaper", "/usr/share/orion/wallpapers/" + th.modelData[2]); Sys.run(["/usr/lib/orion/orion-wm-config"]) } } }
                    Label { text: th.modelData[0]; anchors.horizontalCenter: parent.horizontalCenter } } } }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 12
            Repeater { model: Theme.accents
                Rectangle { required property var modelData; readonly property bool on: Qt.colorEqual(Theme.accent, modelData.color); width: 30; height: 30; radius: 15; color: modelData.color; scale: on ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
                    Icon { visible: parent.on; anchors.centerIn: parent; name: "check"; size: 15; stroke: 2.6; color: Theme.accentInk } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Sys.setSetting("accent", parent.modelData.id) } } } }
        Item { width: 1; height: 2 }
        Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Next"; primary: true; implicitHeight: 40; onClicked: win.step = 2 }
    }
    Step { at: 2
        Title { text: "Get your apps" }
        Text2 { text: "The Store installs Windows apps in one click. An .exe from any website works too: open it and follow its steps." }
        Card { width: parent.width
            SettingRow { icon: "window"; title: "Windows apps"; note: "Ready to go"; Btn { text: "Open the Store"; primary: true; onClicked: Sys.launch(["orion-app", "store"]) } }
            SettingRow { icon: "phone"; title: "Android apps"; note: "Downloads Android once, about 1 GB"; Btn { text: "Turn on"; onClicked: Sys.launch(["orion-app", "install", "--setup", "android"]) } } }
        Item { width: 1; height: 2 }
        Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Done"; implicitHeight: 40; onClicked: win.finish() }
    }
    Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 } dim: true; font.pixelSize: 12; text: win.trial ? "Press the Windows key for Start. If the screen locks, the password is: live" : "Press the Windows key for Start." }
}
