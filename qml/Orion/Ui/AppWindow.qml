import QtQuick
import QtQuick.Window
// Frameless window with Orion's title bar. Put a toolbar in `bar` and the page as children.
// Keep page content 8px clear of the edges: the window corners are rounded.
Window {
    id: win
    property string appTitle: ""
    property bool showTitle: true
    property Component bar: null
    default property alias content: body.data
    readonly property bool big: visibility === Window.Maximized || visibility === Window.FullScreen
    width: 940; height: 620
    minimumWidth: 420; minimumHeight: 320
    visible: true
    title: appTitle
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint

    function toggleMax() { visibility === Window.Maximized ? showNormal() : showMaximized() }

    Rectangle {
        id: frame
        anchors.fill: parent
        color: Theme.bg
        radius: win.big ? 0 : 12
        Behavior on color { ColorAnimation { duration: Theme.normal } }

        Item { id: body; anchors { fill: parent; topMargin: 42 } }
        Item {
            id: head
            width: parent.width; height: 42
            MouseArea {
                anchors.fill: parent
                onPressed: win.startSystemMove()
                onDoubleClicked: win.toggleMax()
            }
            // Controls on the left, like a Mac; quiet until hovered.
            Row {
                id: ctl
                x: 14; anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                HoverHandler { id: hov }
                Repeater {
                    model: [{ i: "close", n: "Close" }, { i: "minus", n: "Minimise" }, { i: "plus", n: "Maximise" }]
                    Rectangle {
                        required property int index
                        required property var modelData
                        width: 14; height: 14; radius: 7
                        color: hov.hovered ? [Theme.bad, Theme.warn, Theme.good][index] : win.active ? Theme.edge : Theme.hover
                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.n
                        Icon { anchors.centerIn: parent; name: modelData.i; size: 10; stroke: 3.2; color: Theme.dark ? "#1a1210" : "#ffffff"; opacity: hov.hovered ? 0.85 : 0 }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: index === 0 ? win.close() : index === 1 ? win.showMinimized() : win.toggleMax() }
                    }
                }
            }
            Label { visible: win.showTitle; anchors.centerIn: parent; text: win.appTitle; font.weight: Font.DemiBold; color: win.active ? Theme.text : Theme.faint; width: Math.min(implicitWidth, parent.width - 200) }
            Loader { anchors { left: ctl.right; leftMargin: 14; right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom } sourceComponent: win.bar }
        }
        Rectangle { anchors.fill: parent; radius: frame.radius; color: "transparent"; border.color: Theme.edge; visible: !win.big; z: 50 }
    }

    // Resize edges
    Repeater {
        model: win.big ? [] : [Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge, Qt.LeftEdge | Qt.BottomEdge, Qt.RightEdge | Qt.BottomEdge, Qt.LeftEdge | Qt.TopEdge, Qt.RightEdge | Qt.TopEdge]
        MouseArea {
            required property int index
            required property var modelData
            readonly property int e: modelData
            readonly property bool corner: index > 3
            readonly property int t: corner ? 12 : 5
            z: 60
            x: e & Qt.RightEdge ? win.width - t : 0
            y: e & Qt.BottomEdge ? win.height - t : 0
            width: corner || (e & (Qt.LeftEdge | Qt.RightEdge)) ? t : win.width
            height: corner || (e & (Qt.TopEdge | Qt.BottomEdge)) ? t : win.height
            cursorShape: corner ? ((e === (Qt.LeftEdge | Qt.TopEdge) || e === (Qt.RightEdge | Qt.BottomEdge)) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor) : (e & (Qt.LeftEdge | Qt.RightEdge)) ? Qt.SizeHorCursor : Qt.SizeVerCursor
            onPressed: win.startSystemResize(e)
        }
    }
}
