import QtQuick
import Orion.Ui
// Centred dock with magnification. `hit` is the input region the shell hands to the compositor.
Item {
    id: root
    property var st
    readonly property real base: Theme.s.dockSize || 44
    readonly property bool magnify: Theme.s.dockMagnify === undefined ? true : Theme.s.dockMagnify
    readonly property real pitch: base + 12
    readonly property alias hit: hitArea
    property alias menuOpen: menu.visible
    readonly property bool autohide: Theme.s.dockAutohide || false
    readonly property bool shown: !autohide || hover.hovered || menu.visible || st.panel === "start"
    height: 340

    // Keep delegates alive across updates so icons slide instead of flickering.
    ListModel { id: model }
    readonly property var items: st.dockItems
    onItemsChanged: sync()
    Component.onCompleted: sync()
    property var byId: ({})
    function sync() {
        const map = {}
        for (const it of items) map[it.id] = it
        byId = map
        for (let i = model.count - 1; i >= 0; i--) if (!map[model.get(i).key]) model.remove(i)
        for (let i = 0; i < items.length; i++) {
            let at = -1
            for (let j = 0; j < model.count; j++) if (model.get(j).key === items[i].id) { at = j; break }
            if (at < 0) model.insert(Math.min(i, model.count), { key: items[i].id })
            else if (at !== i && i < model.count) model.move(at, i, 1)
        }
    }

    property real mx: -9999
    property real amount: hover.hovered && magnify && !menu.visible ? 1 : 0
    Behavior on amount { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    readonly property int count: model.count + 1
    function grow(slot) {
        if (amount === 0) return 1
        const centre = width / 2 + (slot - (count - 1) / 2) * pitch
        const d = (mx - centre) / (pitch * 1.35)
        return 1 + 0.5 * amount * Math.exp(-d * d)
    }

    Item { id: hitArea; x: root.shown ? plate.x : 0; width: root.shown ? plate.width : root.width; y: root.shown ? plate.y - (hover.hovered ? root.base * 0.5 : 0) : root.height - 3; height: root.height - y }

    Item {
        id: holder
        anchors.fill: parent
        transform: Translate { y: root.shown ? 0 : root.base + 40; Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } } }
        HoverHandler { id: hover; onPointChanged: if (hovered) root.mx = point.position.x }

        Panel {
            id: plate
            radius: 20
            width: row.width + 16
            height: root.base + 18
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 8
        }
        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: plate.bottom
            height: root.base + 18
            move: Transition { NumberAnimation { property: "x"; duration: Theme.normal; easing.type: Easing.OutCubic } }

            component Slot: Item {
                id: s
                property int pos: 0
                property string tip: ""
                property int dots: 0
                property bool active: false
                property real hop: 0
                property real born: 1
                readonly property real k: root.grow(pos)
                default property alias art: artBox.data
                signal clicked(var mouse)
                width: (root.base * k + 12) * born
                height: parent ? parent.height : 0
                property bool starting: false
                function bounce() { if (Theme.motion && !hopper.running) hopper.restart() }
                onStartingChanged: if (starting) bounce()
                SequentialAnimation {
                    id: hopper
                    NumberAnimation { target: s; property: "hop"; to: 18; duration: 190; easing.type: Easing.OutQuad }
                    NumberAnimation { target: s; property: "hop"; to: 0; duration: 420; easing.type: Easing.OutBounce }
                    PauseAnimation { duration: 260 }
                    onFinished: if (s.starting) hopper.restart()
                }
                Item {
                    id: artBox
                    width: root.base; height: root.base
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - 10 - s.hop
                    transformOrigin: Item.Bottom
                    property real push: sm.pressed ? 0.9 : 1
                    Behavior on push { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                    scale: s.k * push * s.born
                    opacity: s.born
                }
                Rectangle {
                    visible: s.dots > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 6
                    height: 3; radius: 1.5
                    width: s.active ? 16 : 5
                    color: s.active ? Theme.accent : Theme.faint
                    Behavior on width { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Theme.normal } }
                }
                Rectangle {
                    visible: opacity > 0
                    opacity: sm.containsMouse && !menu.visible && s.tip !== "" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: artBox.y + root.base - root.base * s.k - height - 8
                    width: tl.implicitWidth + 18; height: 26; radius: 8
                    color: Theme.raised; border.color: Theme.edge
                    Label { id: tl; anchors.centerIn: parent; text: s.tip; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideNone }
                }
                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; onClicked: m => s.clicked(m) }
            }

            Slot {
                tip: st.panel === "start" ? "" : "Start"
                onClicked: st.toggle("start")
                Rectangle {
                    anchors.fill: parent; anchors.margins: 1; radius: width * 0.26
                    color: st.panel === "start" ? Theme.press : Theme.hover
                    Logo { anchors.centerIn: parent; size: parent.width * 0.62; lit: st.panel === "start" }
                }
            }
            Repeater {
                model: model
                Slot {
                    id: slot
                    required property int index
                    required property string key
                    readonly property var item: root.byId[key] || ({ name: "", icon: "", wins: [], active: false, starting: false })
                    pos: index + 1
                    tip: item.name
                    dots: item.wins.length
                    active: item.active
                    starting: !!item.starting
                    NumberAnimation on born { from: 0; to: 1; duration: Theme.slow; easing.type: Easing.OutBack; running: true }
                    onClicked: m => {
                        if (m.button === Qt.RightButton) return menu.openFor(slot)
                        st.panel = ""
                        if (m.button === Qt.MiddleButton && item.app) { bounce(); st.launchApp(item.app); return }
                        if (!item.wins.length) bounce()
                        st.dockClick(item)
                    }
                    AppIcon { anchors.fill: parent; size: root.base; name: slot.item.icon }
                }
            }
        }
    }
    PopMenu {
        id: menu
        parent: root
        function openFor(slot) {
            const it = slot.item, list = []
            for (const w of it.wins.slice(0, 5)) list.push({ text: w.title || it.name, icon: "window", run: () => st.activateWindow(w) })
            if (it.wins.length) list.push({})
            if (it.app) {
                list.push({ text: it.wins.length ? "New window" : "Open", icon: "plus", run: () => st.launchApp(it.app) })
                list.push({ text: it.pinned ? "Unpin from dock" : "Keep in dock", icon: "pin", run: () => st.togglePin("dock", it.id) })
            }
            if (it.wins.length) list.push({ text: it.wins.length > 1 ? "Close all windows" : "Close", icon: "close", danger: true, run: () => { for (const w of it.wins) st.closeWindow(w) } })
            items = list
            const p = slot.mapToItem(root, slot.width / 2, 0)
            show(p.x - width / 2, plate.y - implicitHeight - 10)
        }
    }
}
