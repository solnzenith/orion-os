import QtQuick
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 320; height: 500; minimumWidth: 290; minimumHeight: 440
    appTitle: "Calculator"
    property string expr: ""
    property string last: ""
    property bool fresh: false
    function value(e) {
        const s = e.replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/(\d+(?:\.\d+)?)%/g, "($1/100)").replace(/\^/g, "**")
        if (!/^[\d\s+\-*\/().]+$/.test(s)) return null
        try { const v = new Function("return (" + s + ")")(); return typeof v === "number" && isFinite(v) ? Math.round(v * 1e12) / 1e12 : null } catch (x) { return null }
    }
    readonly property var live: /[+−×÷%^]/.test(expr) ? value(expr) : null
    function press(k) {
        if (k === "C") { expr = ""; last = ""; return }
        if (k === "back") { expr = fresh ? "" : expr.slice(0, -1); fresh = false; return }
        if (k === "=") { const v = value(expr); if (v === null) { if (expr) bad.restart(); return } last = expr + " ="; expr = String(v).replace("-", "−"); fresh = true; return }
        const op = /[+−×÷^%]/.test(k)
        if (fresh && !op) expr = ""
        fresh = false
        if (op && k !== "−" && k !== "%" && (!expr || /[+−×÷^(]$/.test(expr))) { expr = expr.replace(/[+−×÷^]$/, "") + (expr.length > 1 ? k : ""); return }
        if (k === "." && /\d*\.\d*$/.test(expr)) return
        expr += k === "." && !/\d$/.test(expr) ? "0." : k
    }
    Item {
        anchors { fill: parent; margins: 14; topMargin: 4 }
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            const m = { "*": "×", "/": "÷", "-": "−", "x": "×", ",": "." }
            if (e.modifiers & Qt.ControlModifier && e.key === Qt.Key_C) Sys.copy(win.expr.replace("−", "-"))
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.text === "=") win.press("=")
            else if (e.key === Qt.Key_Backspace) win.press("back")
            else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Delete) win.press("C")
            else if (/^[\d.+%^()*\/\-x,]$/.test(e.text)) win.press(m[e.text] || e.text)
        }
        Column {
            id: scr
            width: parent.width; y: 8; spacing: 2
            Label { width: parent.width; height: 22; horizontalAlignment: Text.AlignRight; dim: true; text: win.last; elide: Text.ElideLeft }
            Label { id: big; width: parent.width; height: 62; horizontalAlignment: Text.AlignRight; text: win.expr || "0"; elide: Text.ElideLeft; font.pixelSize: text.length > 11 ? 28 : 46; font.weight: Font.Light
                SequentialAnimation { id: bad; loops: 2; NumberAnimation { target: big; property: "anchors.rightMargin"; to: 0; duration: 1 } NumberAnimation { target: big; property: "x"; to: 8; duration: 50 } NumberAnimation { target: big; property: "x"; to: 0; duration: 50 } } }
            Label { width: parent.width; height: 22; horizontalAlignment: Text.AlignRight; color: Theme.accentText; text: win.live !== null ? "= " + win.live : "" }
        }
        Grid {
            id: pad
            y: scr.height + 18; columns: 4; spacing: 8
            readonly property real cw: (parent.width - 24) / 4
            readonly property real ch: (parent.height - y - 32) / 5
            Repeater {
                model: ["C", "(", ")", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "%", "0", ".", "="]
                Rectangle {
                    id: k
                    required property string modelData
                    readonly property bool op: /[÷×−+]/.test(modelData)
                    width: pad.cw; height: pad.ch; radius: 12
                    color: modelData === "=" ? (km.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent) : km.containsMouse ? Theme.press : /\d|\./.test(modelData) ? Theme.surface : Theme.hover
                    scale: km.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.fast } }
                    Label { anchors.centerIn: parent; text: k.modelData; font.pixelSize: 20; color: k.modelData === "=" ? Theme.accentInk : k.op ? Theme.accentText : Theme.text }
                    MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onClicked: win.press(k.modelData) }
                }
            }
        }
    }
}
