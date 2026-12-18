import QtQuick
Rectangle {
    color: "#15171c"
    property int n: 0
    readonly property var lines: [["Orion is copying to your PC", "This usually takes under ten minutes."], ["Bring your apps", "Open any .exe or .msi and Orion installs it."], ["One key away", "Press the Windows key to search apps, files and the web."], ["Light on memory", "Orion compresses memory so older PCs can keep more open."]]
    function onActivate() {}
    function onLeave() {}
    Timer { interval: 7000; running: true; repeat: true; onTriggered: { parent.n = (parent.n + 1) % 4 } }
    Column { anchors.centerIn: parent; spacing: 14; width: parent.width - 80
        Image { source: "logo.svg"; width: 96; height: 96; sourceSize.width: 192; sourceSize.height: 192; anchors.horizontalCenter: parent.horizontalCenter
            SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 0.6; duration: 1400; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine } } }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: lines[n][0]; color: "#eceef2"; font.pixelSize: 24; font.family: "Inter"; font.weight: Font.DemiBold }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: lines[n][1]; color: "#a0a7b4"; font.pixelSize: 14; font.family: "Inter"; wrapMode: Text.Wrap }
    }
}
