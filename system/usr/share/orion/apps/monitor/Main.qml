import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 820; height: 600; appTitle: "Task Manager"
    property var procs: []
    property string sortKey: "cpu"
    property string query: ""
    property int sel: 0
    property real cpu: 0
    property real mem: 0
    property real memTotal: 1
    property real swap: 0
    property var cpuHist: []
    property var memHist: []
    property var last: ({})
    property real rx: 0
    property real tx: 0
    property int cores: 1
    readonly property var shown: {
        const l = procs.filter(p => !query || p.name.toLowerCase().includes(query.toLowerCase()))
        return l.sort((a, b) => sortKey === "name" ? a.name.localeCompare(b.name) : b[sortKey] - a[sortKey])
    }
    function tick() {
        const now = Date.now(), dt = last.at ? (now - last.at) / 1000 : 0
        const lines = Sys.read("/proc/stat").split("\n"), c = (lines[0] || "").trim().split(/\s+/).slice(1).map(Number), idle = c[3] + c[4], total = c.slice(0, 8).reduce((a, b) => a + b, 0)
        cores = Math.max(1, lines.filter(l => /^cpu\d/.test(l)).length)
        const m = {}; for (const l of Sys.read("/proc/meminfo").split("\n")) { const f = l.split(/:\s+/); m[f[0]] = parseInt(f[1]) * 1024 }
        let r = 0, t = 0; for (const l of Sys.read("/proc/net/dev").split("\n").slice(2)) { const f = l.trim().split(/[\s:]+/); if (f.length > 9 && f[0] !== "lo") { r += Number(f[1]); t += Number(f[9]) } }
        if (last.total) { cpu = Math.max(0, Math.min(1, 1 - (idle - last.idle) / Math.max(1, total - last.total))); rx = (r - last.r) / dt; tx = (t - last.t) / dt }
        memTotal = m.MemTotal || 1; mem = memTotal - (m.MemAvailable || 0); swap = (m.SwapTotal || 0) - (m.SwapFree || 0)
        cpuHist = cpuHist.concat(cpu).slice(-60); memHist = memHist.concat(mem / memTotal).slice(-60)
        const span = total - (last.total || total)
        Sys.run(["orion-procs"], (code, out) => {
            const was = last.p || {}, cur = {}, l = []
            for (const s of out.split("\n")) { const f = s.split("\t"); if (f.length < 5) continue; const id = Number(f[0]), j = Number(f[1]); cur[id] = j; l.push({ pid: id, mem: Number(f[2]), mine: f[3] === "1", name: f[4], app: f[5] || "", cpu: was[id] !== undefined && span > 0 ? Math.max(0, (j - was[id]) / span) : 0 }) }
            // A Windows app is many processes. Show it as one line, named after the app.
            const apps = {}, rows = []
            for (const x of l) {
                x.pids = [x.pid]
                if (!x.app) { rows.push(x); continue }
                const a = apps[x.app.toLowerCase()]
                if (!a) { x.name = x.app.replace(/\.exe$/i, ""); x.name = x.name.charAt(0).toUpperCase() + x.name.slice(1); apps[x.app.toLowerCase()] = x; rows.push(x); continue }
                a.pids.push(x.pid); a.pid = Math.min(a.pid, x.pid); a.mem += x.mem; a.cpu += x.cpu
            }
            for (const a of Object.values(apps)) if (a.pids.length > 1) a.name += " (" + a.pids.length + ")"
            procs = rows; last = { at: now, idle: idle, total: total, r: r, t: t, p: cur }
        })
    }
    Timer { interval: 2000; running: win.visibility !== Window.Minimized; repeat: true; triggeredOnStart: true; onTriggered: win.tick() }
    component Graph: Rectangle {
        id: g
        property string title; property string big; property string note; property var hist: []; property color ink: Theme.accent
        height: 118; radius: 12; color: Theme.surface; border.color: Theme.line; clip: true
        onHistChanged: cv.requestPaint()
        Canvas { id: cv; anchors { fill: parent; topMargin: 44; margins: 1 }
            onPaint: { const x = getContext("2d"), n = g.hist.length; x.reset(); if (n < 2) return; const sx = width / 59, o = width - (n - 1) * sx; x.beginPath(); for (let i = 0; i < n; i++) x.lineTo(o + i * sx, height - 3 - g.hist[i] * (height - 8)); x.strokeStyle = g.ink; x.lineWidth = 1.8; x.stroke(); x.lineTo(width, height); x.lineTo(o, height); x.closePath(); x.fillStyle = Theme.tint(g.ink, 0.14); x.fill() } }
        Label { x: 14; y: 10; text: g.title; dim: true; font.pixelSize: 12 }
        Label { x: 14; y: 25; text: g.big; font.pixelSize: 19; font.weight: Font.DemiBold }
        Label { anchors { right: parent.right; rightMargin: 14 } y: 29; text: g.note; dim: true; font.pixelSize: 12 }
    }
    Row {
        id: top
        x: 12; y: 2; spacing: 10
        readonly property real w: (win.width - 24 - 20) / 3
        Graph { width: top.w; title: "Processor"; big: Math.round(win.cpu * 100) + "%"; note: win.cores + " threads"; hist: win.cpuHist }
        Graph { width: top.w; title: "Memory"; big: Theme.size(win.mem); note: "of " + Theme.size(win.memTotal); hist: win.memHist; ink: Theme.accents[1].color }
        Rectangle { width: top.w; height: 118; radius: 12; color: Theme.surface; border.color: Theme.line
            Label { x: 14; y: 10; text: "Network"; dim: true; font.pixelSize: 12 }
            Column { x: 14; y: 36; spacing: 8
                Row { spacing: 8; Icon { name: "download"; size: 16; color: Theme.dim } Label { text: Theme.size(Math.max(0, win.rx)) + "/s"; font.weight: Font.DemiBold } }
                Row { spacing: 8; Icon { name: "arrowup"; size: 16; color: Theme.dim } Label { text: Theme.size(Math.max(0, win.tx)) + "/s"; font.weight: Font.DemiBold } }
                Label { text: win.swap > 0 ? Theme.size(win.swap) + " compressed or swapped" : "No swap in use"; dim: true; font.pixelSize: 12 } } }
    }
    Item {
        x: 12; y: 132; width: parent.width - 24; height: 34
        Field { width: 240; icon: "search"; placeholderText: "Find an app or process"; onTextEdited: win.query = text }
        Btn { anchors.right: parent.right; text: "End task"; icon: "close"; danger: true; enabled: win.sel > 0; onClicked: { const p = win.procs.find(x => x.pid === win.sel); win.sel = 0; if (p) Sys.run(["sh", "-c", 'kill "$@"; sleep 2; kill -9 "$@" 2>/dev/null', "sh"].concat(p.pids.map(String)), () => win.tick()) } }
    }
    readonly property var cols: [["Name", "name", 0.56], ["Processor", "cpu", 0.16], ["Memory", "mem", 0.16], ["ID", "pid", 0.12]]
    Row { x: 26; y: 172; height: 28; Repeater { model: win.cols; Label { required property var modelData; width: (win.width - 52) * modelData[2]; height: 28; text: modelData[0]; font.pixelSize: 12; font.weight: Font.Medium; dim: win.sortKey !== modelData[1]; MouseArea { anchors.fill: parent; onClicked: win.sortKey = parent.modelData[1] } } } }
    ListView {
        x: 12; y: 202; width: parent.width - 24; height: parent.height - 212; clip: true; boundsBehavior: Flickable.StopAtBounds
        model: win.shown
        C.ScrollBar.vertical: C.ScrollBar { width: 9 }
        delegate: Rectangle {
            id: pr
            required property var modelData
            width: ListView.view.width; height: 32; radius: 7
            color: win.sel === modelData.pid ? Theme.tint(Theme.accent, 0.2) : ph.containsMouse ? Theme.hover : "transparent"
            Row { x: 14
                Label { width: (win.width - 52) * 0.56; height: 32; text: pr.modelData.name; opacity: pr.modelData.mine ? 1 : 0.65 }
                Label { width: (win.width - 52) * 0.16; height: 32; text: (pr.modelData.cpu * 100).toFixed(1) + "%"; color: pr.modelData.cpu > 0.25 ? Theme.accentText : Theme.text }
                Label { width: (win.width - 52) * 0.16; height: 32; text: Theme.size(pr.modelData.mem) }
                Label { width: (win.width - 52) * 0.12; height: 32; text: pr.modelData.pid; dim: true } }
            MouseArea { id: ph; anchors.fill: parent; hoverEnabled: true; onClicked: win.sel = pr.modelData.pid }
        }
    }
}
