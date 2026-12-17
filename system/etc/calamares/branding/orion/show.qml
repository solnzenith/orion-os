import QtQuick
Rectangle {
    color: "#15171c"
    property int n: 0
    readonly property var lines: [["Orion is copying to your PC", "This usually takes under ten minutes."], ["Bring your apps", "Open a Windows .exe or an Android .apk and Orion installs it."], ["One key away", "Press the Windows key to search apps, files and the web."], ["Light on memory", "Orion compresses memory so older PCs can keep more open."]]
    function onActivate() {}
    function onLeave() {}
    Timer { interval: 7000; running: true; repeat: true; onTriggered: { parent.n = (parent.n + 1) % 4 } }
    Column { anchors.centerIn: parent; spacing: 14; width: parent.width - 80
        Item { width: 90; height: 90; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: [[14, 66, 18], [45, 45, 24], [76, 24, 18]]; Rectangle { x: modelData[0] - width / 2; y: modelData[1] - height / 2; width: modelData[2]; height: width; radius: width / 2; color: index === 1 ? "#ff8552" : "#eceef2"
                SequentialAnimation on opacity { loops: Animation.Infinite; PauseAnimation { duration: index * 220 } NumberAnimation { to: 0.35; duration: 800; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 800; easing.type: Easing.InOutSine } PauseAnimation { duration: 660 - index * 220 } } } } }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: lines[n][0]; color: "#eceef2"; font.pixelSize: 24; font.family: "Inter"; font.weight: Font.DemiBold }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: lines[n][1]; color: "#a0a7b4"; font.pixelSize: 14; font.family: "Inter"; wrapMode: Text.Wrap }
    }
}
