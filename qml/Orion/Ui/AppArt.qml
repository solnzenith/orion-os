import QtQuick
// An app's picture, or its first letter on a coloured tile while there is no picture.
Item {
    id: root
    property string name: ""
    property string icon: ""
    property real size: 48
    width: size; height: size
    readonly property bool plain: icon === "" || im.status === Image.Error
    Rectangle {
        anchors.fill: parent; radius: width * 0.24; visible: root.plain || im.status === Image.Loading
        readonly property real h: { let n = 0; for (const c of root.name) n = (n * 31 + c.charCodeAt(0)) % 360; return n / 360 }
        color: Qt.hsla(h, 0.42, Theme.dark ? 0.36 : 0.7, 1)
        Label { anchors.centerIn: parent; text: root.name.charAt(0).toUpperCase(); font.pixelSize: root.size * 0.44; font.weight: Font.DemiBold; color: Theme.dark ? "#ffffff" : "#1a1d24" }
    }
    AppIcon { id: im; anchors.fill: parent; size: root.size; name: root.icon; visible: !root.plain }
}
