import QtQuick
import Orion.Core
import Orion.Ui
// Windows 11's Start layout: search, pinned grid, recommended, user and power.
Panel {
    id: root
    property var st
    property bool allApps: false
    property string letter: ""
    readonly property bool searching: search.text.trim() !== ""
    readonly property var results: searching ? st.search(search.text) : []
    property int cursor: 0
    onResultsChanged: cursor = 0
    width: 600; height: 620
    radius: 18

    function reset() { search.text = ""; allApps = false; cursor = 0; search.forceActiveFocus() }

    Field {
        id: search
        x: 24; y: 24; width: parent.width - 48; height: 40
        icon: "search"
        placeholderText: "Search apps, files and the web"
        font.pixelSize: 14
        Keys.onEscapePressed: text ? text = "" : st.panel = ""
        Keys.onDownPressed: root.cursor = Math.min(root.results.length - 1, root.cursor + 1)
        Keys.onUpPressed: root.cursor = Math.max(0, root.cursor - 1)
        onAccepted: if (root.results.length) st.runResult(root.results[root.cursor])
    }

    Item {
        id: area
        x: 24; y: 78; width: parent.width - 48; height: parent.height - 78 - 62
        clip: true

        // Home: pinned + recommended
        Item {
            width: parent.width; height: parent.height
            x: root.allApps ? -60 : 0
            opacity: !root.searching && !root.allApps ? 1 : 0
            visible: opacity > 0
            Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Label { text: "Pinned"; font.weight: Font.DemiBold; font.pixelSize: 14; height: 30; x: 8 }
            Btn { anchors.right: parent.right; text: "All apps"; implicitHeight: 28; onClicked: root.allApps = true }
            Grid {
                y: 38; columns: 6
                Repeater {
                    model: st.pinned.map(id => st.app(id)).filter(a => a).slice(0, 18)
                    Tile { required property var modelData; required property int index; app: modelData; slot: index }
                }
            }
            Label { y: 326; text: "Recommended"; font.weight: Font.DemiBold; font.pixelSize: 14; height: 30; x: 8 }
            Label { visible: !st.recent.length; y: 362; x: 8; width: parent.width - 16; text: "Files you open will show up here."; dim: true }
            Grid {
                y: 360; columns: 2
                Repeater {
                    model: st.recent.slice(0, 4)
                    Rectangle {
                        required property var modelData
                        width: area.width / 2; height: 52; radius: 9
                        color: rm.containsMouse ? Theme.hover : "transparent"
                        AppIcon { x: 9; anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 30 }
                        Column {
                            x: 50; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Label { width: parent.width; text: modelData.name; elide: Text.ElideMiddle }
                            Label { width: parent.width; text: modelData.when; dim: true; font.pixelSize: 12 }
                        }
                        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: { st.panel = ""; st.openPath(modelData.path) } }
                    }
                }
            }
        }

        // All apps, A to Z
        Item {
            width: parent.width; height: parent.height
            x: root.allApps ? 0 : 60
            opacity: !root.searching && root.allApps ? 1 : 0
            visible: opacity > 0
            Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            Label { text: "All apps"; font.weight: Font.DemiBold; font.pixelSize: 14; height: 30; x: 8 }
            Btn { anchors.right: parent.right; text: "Back"; icon: "left"; implicitHeight: 28; onClicked: root.allApps = false }
            ListView {
                y: 38; width: parent.width; height: parent.height - 38
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.allApps ? st.apps : []
                section.property: "modelData.letter"
                section.delegate: Label { required property string section; text: section; color: Theme.accentText; font.weight: Font.DemiBold; height: 28; x: 12 }
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 42; radius: 9
                    color: am.containsMouse ? Theme.hover : "transparent"
                    AppIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 28 }
                    Label { x: 50; width: parent.width - 130; anchors.verticalCenter: parent.verticalCenter; text: modelData.name }
                    Badge { text: modelData.os || ""; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? tileMenu.openFor(modelData, parent, m) : st.open(modelData) }
                }
            }
        }

        // Search results
        Column {
            width: parent.width
            visible: root.searching
            Repeater {
                model: root.results
                Rectangle {
                    required property int index
                    required property var modelData
                    readonly property bool best: index === 0
                    width: area.width; height: best ? 66 : 46; radius: 10
                    color: index === root.cursor ? Theme.press : sr.containsMouse ? Theme.hover : "transparent"
                    AppIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: parent.best ? 42 : 28 }
                    Column {
                        x: parent.best ? 68 : 54; width: parent.width - x - 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; text: modelData.name; font.pixelSize: parent.parent.best ? 16 : 13; font.weight: parent.parent.best ? Font.DemiBold : Font.Normal }
                        Label { width: parent.width; text: modelData.note; dim: true; font.pixelSize: 12 }
                    }
                    Badge { text: modelData.os || ""; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
                    MouseArea { id: sr; anchors.fill: parent; hoverEnabled: true; onClicked: st.runResult(modelData) }
                }
            }
        }
    }

    component Tile: Rectangle {
        id: tile
        property var app
        property int slot: 0
        // Tiles settle in one after another, just enough to notice.
        property real come: 1
        readonly property bool here: st.panel === "start"
        onHereChanged: if (here && Theme.motion) settle.restart()
        SequentialAnimation { id: settle
            PropertyAction { target: tile; property: "come"; value: 0 }
            PauseAnimation { duration: tile.slot * 11 }
            NumberAnimation { target: tile; property: "come"; to: 1; duration: Theme.slow; easing.type: Easing.OutQuint } }
        opacity: come
        transform: Translate { y: (1 - tile.come) * 14 }
        width: area.width / 6; height: 92; radius: 10
        color: tm.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 13; size: 38; name: tile.app.icon; scale: tm.pressed ? 0.9 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } } }
        Label { y: 60; x: 4; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: tile.app.name; font.pixelSize: 12 }
        Badge { text: tile.app.os || ""; anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 5 } }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => m.button === Qt.RightButton ? tileMenu.openFor(tile.app, tile, m) : st.open(tile.app) }
    }
    PopMenu {
        id: tileMenu
        function openFor(app, item, m) {
            items = [
                { text: "Open", icon: "plus", run: () => st.open(app) },
                { text: st.pinned.includes(app.id) ? "Unpin from Start" : "Pin to Start", icon: "pin", run: () => st.togglePin("pinned", app.id) },
                { text: st.dock.includes(app.id) ? "Remove from dock" : "Keep in dock", icon: "desktop", run: () => st.togglePin("dock", app.id) },
                {},
                { text: "Uninstall…", icon: "trash", danger: true, enabled: !app.id.startsWith("orion-"), run: () => { st.panel = ""; Sys.launch(["orion-app", "settings", "apps", app.id]) } }
            ]
            const p = item.mapToItem(root, m.x, m.y)
            show(p.x, p.y)
        }
    }

    // Footer
    Rectangle { x: 1; y: parent.height - 59; width: parent.width - 2; height: 1; color: Theme.line }
    Rectangle {
        x: 18; y: parent.height - 49; height: 40; width: un.implicitWidth + 60; radius: 9
        color: um.containsMouse ? Theme.hover : "transparent"
        Rectangle { x: 8; width: 28; height: 28; radius: 14; anchors.verticalCenter: parent.verticalCenter; color: Theme.accent
            Label { anchors.centerIn: parent; text: (st.userName || "O").charAt(0).toUpperCase(); color: Theme.accentInk; font.weight: Font.Bold } }
        Label { id: un; x: 46; anchors.verticalCenter: parent.verticalCenter; text: st.userName }
        MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; onClicked: { st.panel = ""; Sys.launch(["orion-app", "settings", "account"]) } }
    }
    IconBtn { anchors.right: parent.right; anchors.rightMargin: 20; y: parent.height - 47; size: 36; icon: "power"; tip: "Power"; onClicked: st.panel = "power" }
}
