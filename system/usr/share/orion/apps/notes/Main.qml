import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 820; height: 600
    property string file: Sys.args[0] ? Sys.localPath(Sys.args[0]) : ""
    property string saved: ""
    readonly property bool dirty: ed.text !== saved
    property bool closing: false
    property real zoom: 14
    appTitle: (file ? file.split("/").pop() : "Untitled") + (dirty ? "  •" : "")
    Component.onCompleted: { if (file && Sys.exists(file)) { saved = Sys.read(file); ed.text = saved } ed.forceActiveFocus() }
    onClosing: c => { if (dirty && !closing) { c.accepted = false; ask.open() } }
    function save(then) {
        if (!file) { name.value = "Untitled.txt"; name.then = then || null; name.open(); return }
        if (Sys.write(file, ed.text)) { saved = ed.text; note.text = "Saved"; wipe.restart(); if (then) then() }
        else { note.text = "Couldn't save here. You may not have permission."; wipe.restart() }
    }
    bar: Component { Item {
        Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 2
            IconBtn { size: 30; icon: "undo"; tip: "Undo"; enabled: ed.canUndo; onClicked: ed.undo() }
            IconBtn { size: 30; icon: "redo"; tip: "Redo"; enabled: ed.canRedo; onClicked: ed.redo() }
            IconBtn { size: 30; icon: "search"; tip: "Find (Ctrl+F)"; active: find.visible; onClicked: win.toggleFind() }
            IconBtn { size: 30; icon: "save"; tip: "Save (Ctrl+S)"; enabled: win.dirty; onClicked: win.save() } }
    } }
    function toggleFind() { find.visible = !find.visible; find.visible ? fq.forceActiveFocus() : ed.forceActiveFocus() }
    function next(back) {
        const t = ed.text.toLowerCase(), q = fq.text.toLowerCase(); if (!q) return
        let i = back ? t.lastIndexOf(q, ed.selectionStart - 1) : t.indexOf(q, ed.selectionEnd)
        if (i < 0) i = back ? t.lastIndexOf(q) : t.indexOf(q)
        if (i >= 0) ed.select(i, i + q.length)
        miss.visible = i < 0
    }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.save() }
    Shortcut { sequence: "Ctrl+F"; onActivated: win.toggleFind() }
    Shortcut { sequence: "Ctrl+N"; onActivated: Sys.launch(["orion-app", "notes"]) }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.zoom = Math.min(40, win.zoom + 1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.zoom = Math.max(8, win.zoom - 1) }
    Rectangle {
        id: find
        visible: false; z: 5; anchors { right: parent.right; rightMargin: 20 } width: 340; height: 46; radius: 10; color: Theme.raised; border.color: Theme.edge
        Field { id: fq; x: 7; y: 7; width: 232; implicitHeight: 32; icon: "search"; placeholderText: "Find"; onAccepted: win.next(false); onTextEdited: { miss.visible = false; ed.deselect(); ed.cursorPosition = 0; win.next(false) } Keys.onEscapePressed: win.toggleFind() }
        Label { id: miss; visible: false; x: 160; height: 46; text: "No match"; color: Theme.warn; font.pixelSize: 12 }
        Row { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } IconBtn { size: 28; icon: "up"; tip: "Previous"; onClicked: win.next(true) } IconBtn { size: 28; icon: "down"; tip: "Next"; onClicked: win.next(false) } IconBtn { size: 28; iconSize: 14; icon: "close"; tip: "Close"; onClicked: win.toggleFind() } }
    }
    C.ScrollView {
        anchors { fill: parent; leftMargin: 10; rightMargin: 6; bottomMargin: 32 }
        C.TextArea {
            id: ed
            wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
            color: Theme.text; font.family: Theme.mono; font.pixelSize: win.zoom
            selectionColor: Theme.tint(Theme.accent, 0.4); selectedTextColor: Theme.text
            placeholderText: "Start typing"; placeholderTextColor: Theme.faint
            leftPadding: 16; rightPadding: 16; topPadding: 8; background: null
            Keys.onTabPressed: insert(cursorPosition, "    ")
        }
    }
    Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 26; rightMargin: 26 } height: 30
        Label { id: note; height: 30; dim: true; font.pixelSize: 12 }
        Label { anchors.right: parent.right; height: 30; dim: true; font.pixelSize: 12
            text: { const t = ed.text, p = t.slice(0, ed.cursorPosition).split("\n"); const w = (t.match(/\S+/g) || []).length; return "Line " + p.length + ", column " + (p[p.length - 1].length + 1) + "   " + w + (w === 1 ? " word" : " words") } }
    }
    Timer { id: wipe; interval: 3500; onTriggered: note.text = "" }
    Sheet { id: name; property var then: null; title: "Save as"; body: "Saved in Documents."; ask: true; okText: "Save"; onAccepted: v => { if (!v || v.includes("/")) return; Sys.mkdir("~/Documents"); const p = Sys.home + "/Documents/" + v; if (Sys.exists(p)) { note.text = "There's already a file called " + v; wipe.restart(); return } win.file = p; win.save(then) } }
    Sheet { id: ask; title: "Save your changes?"; body: "Your changes are lost if you don't save them."; okText: "Save"; cancelText: "Keep editing"; onAccepted: win.save(() => win.close())
        Btn { text: "Don't save"; danger: true; onClicked: { win.closing = true; win.close() } } }
}
