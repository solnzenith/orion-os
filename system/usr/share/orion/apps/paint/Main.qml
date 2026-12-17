import QtQuick
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 980; height: 660; appTitle: "Paint"; showTitle: false
    property string file: Sys.args[0] ? Sys.localPath(Sys.args[0]) : ""
    property string tool: "brush"
    property color ink: "#1a1d24"
    property real thick: 5
    property var strokes: []
    property var undone: []
    property var cur: null
    property bool dirty: false
    property string note: ""
    readonly property var colors: ["#1a1d24", "#ffffff", "#e5484d", "#ff8552", "#e9c46a", "#2f9e64", "#3f7fe8", "#8a63d2", "#ec7fb4", "#8b5e3c"]
    function undo() { if (strokes.length) { undone = undone.concat(strokes[strokes.length - 1]); strokes = strokes.slice(0, -1); cv.full = true; cv.requestPaint() } }
    function redo() { if (undone.length) { strokes = strokes.concat(undone[undone.length - 1]); undone = undone.slice(0, -1); cv.full = true; cv.requestPaint() } }
    function save() {
        Sys.mkdir("~/Pictures"); const p = Sys.home + "/Pictures/Drawing " + Qt.formatDateTime(new Date(), "yyyy-MM-dd hh.mm.ss") + ".png"
        sheet.grabToImage(r => { note = r.saveToFile(p) ? "Saved to Pictures" : "Couldn't save the picture"; dirty = dirty && note !== "Saved to Pictures"; wipe.restart() }, Qt.size(sheet.width, sheet.height))
    }
    Timer { id: wipe; interval: 3000; onTriggered: win.note = "" }
    Shortcut { sequence: "Ctrl+Z"; onActivated: win.undo() }
    Shortcut { sequences: ["Ctrl+Y", "Ctrl+Shift+Z"]; onActivated: win.redo() }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.save() }
    bar: Component { Item {
        Row { anchors.verticalCenter: parent.verticalCenter; spacing: 3
            Repeater { model: [["brush", "Brush", "brush"], ["line", "Line", "minus"], ["rect", "Rectangle", "square"], ["oval", "Circle", "circle"], ["eraser", "Eraser", "eraser"]]
                IconBtn { required property var modelData; icon: modelData[2]; tip: modelData[1]; active: win.tool === modelData[0]; onClicked: win.tool = modelData[0] } }
            Item { width: 10; height: 1 }
            Repeater { model: win.colors
                Rectangle { required property color modelData; readonly property bool on: Qt.colorEqual(win.ink, modelData); width: 20; height: 20; radius: 10; color: modelData; anchors.verticalCenter: parent.verticalCenter; border.width: on ? 3 : 1; border.color: on ? Theme.accent : Theme.edge; scale: on ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } } MouseArea { anchors.fill: parent; onClicked: { win.ink = modelData; if (win.tool === "eraser") win.tool = "brush" } } } }
            Item { width: 10; height: 1 }
            Slide { width: 110; from: 1; to: 40; value: win.thick; onMoved: v => win.thick = v; anchors.verticalCenter: parent.verticalCenter } }
        Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 2
            Label { height: 32; text: win.note; dim: true; rightPadding: 8 }
            IconBtn { icon: "undo"; tip: "Undo"; enabled: win.strokes.length > 0; onClicked: win.undo() }
            IconBtn { icon: "redo"; tip: "Redo"; enabled: win.undone.length > 0; onClicked: win.redo() }
            IconBtn { icon: "save"; tip: "Save"; onClicked: win.save() } }
    } }
    Item {
        id: sheet
        anchors { fill: parent; margins: 10; topMargin: 2 }
        Rectangle { anchors.fill: parent; color: "#ffffff" }
        Image { anchors.fill: parent; source: win.file ? Sys.fileUrl(win.file) : ""; fillMode: Image.PreserveAspectFit }
        Canvas {
            id: cv
            anchors.fill: parent
            property bool full: true
            onWidthChanged: full = true
            onHeightChanged: full = true
            function draw(x, s, from) {
                x.globalCompositeOperation = s.tool === "eraser" ? "destination-out" : "source-over"
                x.strokeStyle = s.ink; x.lineWidth = s.w; x.lineCap = "round"; x.lineJoin = "round"; x.beginPath()
                const p = s.p, a = p[0], b = p[p.length - 1]
                if (s.tool === "line") { x.moveTo(a.x, a.y); x.lineTo(b.x, b.y) }
                else if (s.tool === "rect") x.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(b.x - a.x), Math.abs(b.y - a.y))
                else if (s.tool === "oval") x.ellipse(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(b.x - a.x), Math.abs(b.y - a.y))
                else { const i0 = Math.max(0, from || 0); x.moveTo(p[i0].x, p[i0].y); if (p.length === 1) x.lineTo(a.x + 0.1, a.y); for (let i = i0 + 1; i < p.length; i++) x.lineTo(p[i].x, p[i].y) }
                x.stroke()
            }
            onPaint: {
                const x = getContext("2d"), s = win.cur, free = s && (s.tool === "brush" || s.tool === "eraser")
                if (full || (s && !free)) { x.reset(); for (const k of win.strokes) draw(x, k); full = false; if (s) draw(x, s) }
                else if (s) { draw(x, s, s.done); s.done = s.p.length - 1 }
            }
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.CrossCursor
            onPressed: m => { win.cur = { tool: win.tool, ink: String(win.ink), w: win.tool === "eraser" ? win.thick * 2.5 : win.thick, p: [{ x: m.x, y: m.y }], done: 0 }; cv.requestPaint() }
            onPositionChanged: m => { if (win.cur) { win.cur.p.push({ x: m.x, y: m.y }); cv.requestPaint() } }
            onReleased: { if (win.cur) { win.strokes = win.strokes.concat(win.cur); win.cur = null; win.undone = []; win.dirty = true; cv.full = true; cv.requestPaint() } }
        }
    }
}
