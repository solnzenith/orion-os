import QtQuick
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 960; height: 660
    property string file: Sys.args[0] ? Sys.localPath(Sys.args[0]) : ""
    property string folder: file && Sys.exists(file) ? Sys.info(file).parent : Sys.home + "/Pictures"
    property var pics: []
    property bool viewing: file !== ""
    property real turn: 0
    property real zoom: 1
    readonly property int at: pics.findIndex(p => p.path === file)
    appTitle: viewing ? file.split("/").pop() : "Photos"
    function scan() {
        let out = Sys.list(folder).filter(i => i.mime.startsWith("image/"))
        if (!viewing) for (const d of Sys.list(folder).filter(i => i.dir)) out = out.concat(Sys.list(d.path).filter(i => i.mime.startsWith("image/")))
        pics = out.sort((a, b) => b.modified - a.modified)
    }
    Component.onCompleted: scan()
    function go(n) { if (pics.length) { file = pics[(at + n + pics.length) % pics.length].path; turn = 0; zoom = 1 } }
    bar: Component { Item {
        IconBtn { anchors.verticalCenter: parent.verticalCenter; visible: win.viewing; icon: "grid"; tip: "All photos"; onClicked: { win.viewing = false; win.file = ""; win.folder = Sys.home + "/Pictures"; win.scan() } }
        Row { visible: win.viewing; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 2
            IconBtn { icon: "zoomout"; tip: "Zoom out"; onClicked: win.zoom = Math.max(0.2, win.zoom / 1.25) }
            IconBtn { icon: "zoomin"; tip: "Zoom in"; onClicked: win.zoom = Math.min(8, win.zoom * 1.25) }
            IconBtn { icon: "rotate"; tip: "Rotate"; onClicked: win.turn += 90 }
            IconBtn { icon: "brush"; tip: "Edit in Paint"; onClicked: Sys.launch(["orion-app", "paint", win.file]) }
            IconBtn { icon: "desktop"; tip: "Set as wallpaper"; onClicked: Sys.setSetting("wallpaper", win.file) }
            IconBtn { icon: "trash"; tip: "Move to Trash"; onClicked: { const f = win.file; win.go(1); Sys.run(["gio", "trash", "--", f], () => { win.scan(); if (win.file === f) { win.viewing = false; win.file = "" } }) } } }
    } }
    GridView {
        visible: !win.viewing
        anchors { fill: parent; leftMargin: 12; rightMargin: 6; bottomMargin: 8 }
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 190))); cellHeight: cellWidth * 0.76; clip: true
        model: win.viewing ? [] : win.pics
        delegate: Item {
            id: t
            required property var modelData
            width: GridView.view.cellWidth; height: GridView.view.cellHeight
            Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 8; color: Theme.surface; clip: true
                Image { anchors.fill: parent; source: Sys.fileUrl(t.modelData.path); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 380; scale: tm.containsMouse ? 1.04 : 1; opacity: status === Image.Ready ? 1 : 0; Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } Behavior on opacity { NumberAnimation { duration: Theme.normal } } }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: { win.file = t.modelData.path; win.viewing = true; win.turn = 0; win.zoom = 1 } } }
        }
    }
    Column { visible: !win.viewing && !win.pics.length; anchors.centerIn: parent; spacing: 8
        Icon { name: "image"; size: 44; stroke: 1.2; color: Theme.faint; anchors.horizontalCenter: parent.horizontalCenter }
        Label { text: "Pictures you save to your Pictures folder show up here."; dim: true } }
    Item {
        visible: win.viewing
        anchors { fill: parent; margins: 8; topMargin: 0 }
        clip: true; focus: win.viewing
        Keys.onLeftPressed: win.go(-1)
        Keys.onRightPressed: win.go(1)
        Keys.onEscapePressed: win.visibility === Window.FullScreen ? win.showNormal() : win.close()
        Image { id: im; anchors.centerIn: parent; width: parent.width; height: parent.height; source: win.viewing && win.file ? Sys.fileUrl(win.file) : ""; asynchronous: true; autoTransform: true; fillMode: Image.PreserveAspectFit; rotation: win.turn; mipmap: true
            scale: win.zoom * (win.turn % 180 ? Math.min(1, height / width) : 1)
            Behavior on rotation { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } } Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } } }
        Label { visible: im.status === Image.Error; anchors.centerIn: parent; text: "This picture can't be opened."; dim: true }
        WheelHandler { onWheel: e => win.zoom = Math.max(0.2, Math.min(8, win.zoom * (e.angleDelta.y > 0 ? 1.15 : 0.87))) }
        DragHandler { target: im; enabled: win.zoom > 1 }
        HoverHandler { id: vh }
        IconBtn { x: 10; anchors.verticalCenter: parent.verticalCenter; size: 44; icon: "left"; tip: "Previous"; visible: win.pics.length > 1; opacity: vh.hovered ? 1 : 0; onClicked: win.go(-1) }
        IconBtn { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } size: 44; icon: "right"; tip: "Next"; visible: win.pics.length > 1; opacity: vh.hovered ? 1 : 0; onClicked: win.go(1) }
    }
}
