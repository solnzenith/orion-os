import QtQuick
import Orion.Core
import Orion.Ui
Item {
    id: root
    readonly property string want: Theme.s.wallpaper || "/usr/share/orion/wallpapers/belt.jpg"
    property int front: 0
    onWantChanged: swap()
    Component.onCompleted: swap()
    function swap() {
        const back = front === 0 ? b : a
        back.source = Sys.fileUrl(want)
        if (back.status === Image.Ready) front = 1 - front
    }
    Rectangle { anchors.fill: parent; color: "#0e1118" }
    component Pic: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, 0)
        Behavior on opacity { NumberAnimation { duration: Theme.motion ? 700 : 0; easing.type: Easing.InOutQuad } }
    }
    Pic { id: a; opacity: root.front === 0 ? 1 : 0; onStatusChanged: if (status === Image.Ready) root.front = 0 }
    Pic { id: b; opacity: root.front === 1 ? 1 : 0; onStatusChanged: if (status === Image.Ready) root.front = 1 }
}
