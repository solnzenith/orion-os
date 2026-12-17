import QtQuick
import Orion.Core
import Orion.Ui

// Everything the panels show. shell.qml feeds it from Linux services; the preview feeds it samples.
QtObject {
    id: st
    property string panel: ""                 // start | control | calendar | system | power
    property date now: new Date()
    property var apps: []                     // {id, name, generic, icon, keywords, categories, raw}
    property var windows: []                  // {id, title, active, minimized, raw}
    property var recent: []                   // {name, path, icon, when}
    property var notes: []                    // {id, app, icon, title, body, actions, raw}
    property var tray: []                     // {id, icon, title, raw}
    property var networks: []                 // {ssid, strength, secure, active}
    property string activeTitle: ""
    property string userName: Sys.user

    property bool wifiOn: true
    property bool wired: false
    property string ssid: ""
    property int strength: 0
    property string wifiError: ""
    property bool wifiBusy: false
    property bool btOn: false
    property bool hasBt: true
    property bool nightOn: false
    property bool dnd: Theme.s.dnd || false
    property bool hasBattery: false
    property real battery: 1
    property bool charging: false
    property string powerMode: "balanced"
    property real volume: 0.5
    property bool muted: false
    property bool hasBacklight: false
    property real brightness: 1
    property var media: null                  // {title, artist, playing, raw}

    signal launchApp(var app)
    signal activateWindow(var win)
    signal minimizeWindow(var win)
    signal closeWindow(var win)
    signal openPath(string path)
    signal setVolume(real v)
    signal setMuted(bool m)
    signal setBrightness(real v)
    signal setWifi(bool on)
    signal scanWifi()
    signal joinWifi(string ssid, string password)
    signal setBluetooth(bool on)
    signal setNight(bool on)
    signal setPowerMode(string mode)
    signal dismissNote(var note)
    signal noteAction(var note, var action)
    signal clickTray(var item, int button)
    signal mediaKey(string key)
    signal session(string action)             // lock | logout | sleep | restart | shutdown

    readonly property var pinned: Theme.s.pinned || ["orion-files", "firefox-esr", "orion-store", "orion-settings", "orion-terminal", "orion-notes", "orion-calculator", "orion-photos", "orion-media", "orion-monitor", "orion-paint", "orion-clock", "orion-snip", "orion-camera", "org.gnome.DiskUtility", "orion-android"]
    readonly property var dock: Theme.s.dock || ["orion-files", "firefox-esr", "orion-store", "orion-notes", "orion-photos", "orion-terminal", "orion-settings"]

    function toggle(p) { panel = panel === p ? "" : p }
    function app(id) { for (const a of apps) if (a.id === id) return a; return null }
    function open(a) { panel = ""; launchApp(a) }
    function openId(id) { const a = app(id); if (a) open(a) }
    function togglePin(list, id) {
        const cur = (list === "dock" ? dock : pinned).slice()
        const i = cur.indexOf(id)
        i < 0 ? cur.push(id) : cur.splice(i, 1)
        Sys.setSetting(list, cur)
    }

    // Apps on their way: the dock keeps their icon hopping until the first window shows.
    property var launching: ({})
    function starting(a) { const l = Object.assign({}, launching); l[a.id] = Date.now(); launching = l }
    onWindowsChanged: if (Object.keys(launching).some(id => windows.some(w => w.id === id))) tidyLaunching()
    function tidyLaunching() {
        const l = {}, now = Date.now()
        for (const id in launching) if (now - launching[id] < (/^(win-|waydroid)/.test(id) ? 40000 : 9000) && !windows.some(w => w.id === id)) l[id] = launching[id]
        launching = l
    }
    property Timer launchTimer: Timer { interval: 1500; repeat: true; running: Object.keys(st.launching).length > 0; onTriggered: st.tidyLaunching() }

    // Pinned apps first, then anything else that is running.
    readonly property var dockItems: {
        const out = [], seen = {}
        const add = (id, pin) => {
            const a = app(id), wins = windows.filter(w => w.id === id)
            if (seen[id] || (!a && !wins.length) || (!pin && !wins.length && !launching[id])) return
            seen[id] = true
            out.push({ id: id, name: a ? a.name : (wins[0].title || id), icon: a ? a.icon : (wins[0].icon || id), pinned: pin, wins: wins, starting: !!launching[id] && !wins.length, active: wins.some(w => w.active), app: a })
        }
        for (const id of dock) add(id, true)
        for (const w of windows) add(w.id, false)
        for (const id in launching) add(id, false)
        return out
    }
    function dockClick(item) {
        if (!item.wins.length) { if (item.app) launchApp(item.app); return }
        if (item.active && item.wins.length === 1) { minimizeWindow(item.wins[0]); return }
        const i = item.wins.findIndex(w => w.active)
        activateWindow(item.wins[(i + 1) % item.wins.length])
    }

    function calc(q) {
        if (!/^[\d\s+\-*\/().,%^]+$/.test(q) || !/\d\s*[+\-*\/%^]/.test(q)) return null
        try {
            const v = new Function("return (" + q.replace(/,/g, "").replace(/\^/g, "**") + ")")()
            return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : null
        } catch (e) { return null }
    }
    function search(q) {
        q = q.trim().toLowerCase()
        if (!q) return []
        const out = [], c = calc(q)
        if (c !== null) out.push({ kind: "calc", name: c, note: "Press Enter to copy", icon: "orion-calculator" })
        const hits = []
        for (const a of apps) {
            const n = a.name.toLowerCase()
            let s = n === q ? 100 : n.startsWith(q) ? 80 : n.split(/\s+/).some(w => w.startsWith(q)) ? 60 : n.includes(q) ? 40
                  : (a.generic + " " + a.keywords).toLowerCase().includes(q) ? 20 : 0
            if (s) hits.push({ s: s, kind: "app", name: a.name, note: a.generic || "App", icon: a.icon, os: a.os || "", app: a })
        }
        hits.sort((x, y) => y.s - x.s || x.name.localeCompare(y.name))
        for (const h of hits.slice(0, 6)) out.push(h)
        for (const f of recent.filter(f => f.name.toLowerCase().includes(q)).slice(0, 3)) out.push({ kind: "file", name: f.name, note: "Recent file", icon: f.icon, path: f.path })
        out.push({ kind: "store", name: "Search the Store for “" + q + "”", note: "Orion Store", icon: "orion-store", q: q })
        out.push({ kind: "web", name: "Search the web for “" + q + "”", note: "Opens your browser", icon: "firefox-esr", q: q })
        return out
    }
    function runResult(r) {
        panel = ""
        if (r.kind === "app") launchApp(r.app)
        else if (r.kind === "file") openPath(r.path)
        else if (r.kind === "calc") Sys.copy(r.name)
        else if (r.kind === "store") Sys.launch(["orion-app", "store", "--search", r.q])
        else Sys.launch(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(r.q)])
    }
    readonly property string netIcon: wired ? "ethernet" : wifiOn && ssid ? "wifi" : "wifi0"
    readonly property string volIcon: muted || volume <= 0.001 ? "mute" : volume < 0.5 ? "volume1" : "volume"
}
