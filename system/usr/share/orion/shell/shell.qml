//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Orion.Core
import Orion.Ui
import Orion.Shell

ShellRoot {
    id: shell
    readonly property var state: st   // for items whose own "st" hides this one
    readonly property var mainScreen: Quickshell.screens[0]
    readonly property bool live: Sys.exists("/run/live/medium")

    // ── State ────────────────────────────────────────────────────────────────
    ShellState {
        id: st
        now: clock.date
        apps: shell.readApps(DesktopEntries.applications.values)
        windows: ToplevelManager.toplevels.values.map(t => {
            const id = shell.idFor(t.appId)
            return { id: id, title: t.title, active: t.activated, minimized: t.minimized, raw: t }
        })
        activeTitle: {
            const w = ToplevelManager.activeToplevel
            if (!w || !w.activated) return ""
            const a = app(shell.idFor(w.appId))
            return a ? a.name : w.title
        }
        tray: SystemTray.items.values.map(i => ({ id: i.id, icon: i.icon, title: i.title, raw: i }))
        notes: notifier.trackedNotifications.values.map(shell.noteOf).reverse()
        volume: shell.sink && shell.sink.audio ? Math.min(1, shell.sink.audio.volume) : 0
        muted: shell.sink && shell.sink.audio ? shell.sink.audio.muted : false
        hasBattery: UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
        battery: UPower.displayDevice ? UPower.displayDevice.percentage : 1
        charging: UPower.displayDevice ? (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged) : false
        media: {
            const p = Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0]
            return p && p.trackTitle ? { title: p.trackTitle, artist: p.trackArtist || "", playing: p.isPlaying, raw: p } : null
        }

        onLaunchApp: a => {
            starting(a)
            if (a.id.startsWith("waydroid.") && a.id !== "waydroid.") Sys.launch(["/usr/lib/orion/orion-android", "launch", a.id.slice(9)])
            // Orion's own apps ask for the administrator's password, so they stay in the desktop's session. Windows apps find their own place.
            else if (/^(orion-|win-)/.test(a.id) || a.raw.runInTerminal || !a.raw.command || !a.raw.command.length) a.raw.execute()
            else Sys.launch(["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "--", "env", "-u", "QT_NO_XDG_DESKTOP_PORTAL"].concat(Array.from(a.raw.command)))
        }
        onActivateWindow: w => { w.raw.minimized = false; w.raw.activate() }
        onMinimizeWindow: w => w.raw.minimized = true
        onCloseWindow: w => w.raw.close()
        onOpenPath: p => Sys.launch(["orion-open", p])
        onSetVolume: v => { if (shell.sink) { shell.sink.audio.muted = false; shell.sink.audio.volume = v } }
        onSetMuted: m => { if (shell.sink) shell.sink.audio.muted = m }
        onSetBrightness: v => { brightness = v; Sys.run(["brightnessctl", "-q", "-c", "backlight", "set", Math.round(v * 100) + "%"]) }
        onSetWifi: on => { wifiOn = on; Sys.run(["nmcli", "radio", "wifi", on ? "on" : "off"], () => net.restart()) }
        onScanWifi: { wifiError = ""; Sys.run(["nmcli", "device", "wifi", "rescan"], () => shell.readNetworks()); shell.readNetworks(); rescan.left = 12; rescan.restart() }
        onJoinWifi: (ssid, pw) => shell.join(ssid, pw)
        onSetBluetooth: on => { btOn = on; Sys.run(["sh", "-c", on ? "rfkill unblock bluetooth; bluetoothctl power on" : "bluetoothctl power off"], () => shell.readBluetooth()) }
        onSetNight: on => { nightOn = on; on ? night.running = true : night.running = false }
        onSetPowerMode: m => Sys.run(["powerprofilesctl", "set", m], () => powerMode = m)
        onDismissNote: n => n.raw.dismiss()
        onNoteAction: (n, a) => { a.raw.invoke(); n.raw.dismiss() }
        onClickTray: (i, b) => { if (b === Qt.LeftButton && !i.raw.onlyMenu) i.raw.activate(); else if (i.raw.hasMenu) i.raw.display(bar, bar.width - 260, bar.height) }
        onMediaKey: k => { if (!media) return; if (k === "next") media.raw.next(); else if (k === "prev") media.raw.previous(); else media.raw.togglePlaying() }
        onSession: a => shell.session(a)
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: shell.sink ? [shell.sink] : [] }
    Process { id: night; command: ["gammastep", "-m", "wayland", "-P", "-O", "4200"] }

    function readApps(list) {
        const seen = {}, out = []
        for (const e of list) {
            if (e.noDisplay || !e.name || seen[e.id] || /^(waydroid\.(com\.android\.|org\.lineageos\.|org\.chromium\.webview)|waydroid$)/i.test(e.id)) continue
            seen[e.id] = true
            const name = e.id === "firefox-esr" ? "Firefox" : e.name, l = name.charAt(0).toUpperCase()
            const os = e.id.startsWith("waydroid.") ? "Android" : /^(orion-|win-|firefox-esr$|org\.gnome\.DiskUtility$)/.test(e.id) ? "" : "Linux"
            out.push({ id: e.id, name: name, os: os, wm: (e.startupClass || "").toLowerCase(), generic: e.genericName || e.comment || "", icon: e.icon, keywords: (e.keywords || []).join(" "), categories: (e.categories || []).join(" "), letter: /[A-Z]/.test(l) ? l : "#", raw: e })
        }
        return out.sort((a, b) => a.name.localeCompare(b.name))
    }
    // Windows and Android stop by themselves a little after their last window closes.
    property var foreign: []
    function watchForeign() {
        const now = [...new Set(ToplevelManager.toplevels.values.map(t => (t.appId || "").toLowerCase()).filter(i => i.endsWith(".exe") || i.startsWith("waydroid.")))]
        if (foreign.some(i => !now.includes(i))) idle.restart()
        foreign = now
    }
    Connections { target: st; function onWindowsChanged() { shell.watchForeign() } function onAppsChanged() { idle.restart() } }
    Timer { id: idle; interval: 90000; onTriggered: Sys.run(["/usr/lib/orion/orion-idle"].concat(shell.foreign), code => { if (code === 3) idle.restart() }) }
    function idFor(appId) {
        if (!appId) return "unknown"
        if (DesktopEntries.byId(appId)) return appId
        const low = appId.toLowerCase(), own = st.apps.find(a => a.wm === low)
        if (own) return own.id
        const e = DesktopEntries.heuristicLookup(appId)
        return e ? e.id : appId
    }
    function noteOf(n) {
        return { id: n.id, app: n.appName, icon: n.image || n.appIcon || n.desktopEntry || "orion-settings", title: n.summary, body: n.body.replace(/<[^>]*>/g, ""),
                 actions: n.actions.filter(a => a.identifier !== "default").map(a => ({ text: a.text, raw: a })), raw: n }
    }

    // ── Network, Bluetooth, power, brightness ────────────────────────────────
    // nmcli separates with ":" and writes a real ":" as "\:". Qt's engine has no look-behind, so this goes letter by letter.
    function cells(line) {
        const out = [""]
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) out[out.length - 1] += line[++i]
            else if (line[i] === ":") out.push("")
            else out[out.length - 1] += line[i]
        }
        return out
    }
    function readNet() {
        Sys.run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"], (c, out) => {
            let wired = false, ssid = ""
            for (const l of out.split("\n")) {
                const f = cells(l)
                if (!(f[1] || "").startsWith("connected")) continue
                if (f[0] === "ethernet") wired = true
                if (f[0] === "wifi") ssid = f[2]
            }
            st.wired = wired; st.ssid = ssid
        })
        Sys.run(["nmcli", "radio", "wifi"], (c, out) => st.wifiOn = out.trim() === "enabled")
    }
    function readNetworks() {
        Sys.run(["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"], (c, known) => {
            const k = {}
            for (const l of known.split("\n")) { const f = cells(l); if ((f[1] || "").includes("wireless")) k[f[0]] = true }
            Sys.run(["nmcli", "-t", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "device", "wifi", "list", "--rescan", "no"], (c2, out) => {
                const best = {}
                for (const l of out.split("\n")) {
                    const f = cells(l)
                    if (f.length < 4 || !f[3]) continue
                    const n = { active: f[0] === "*", strength: Number(f[1]), secure: f[2] !== "" && f[2] !== "--", ssid: f[3], known: !!k[f[3]] }
                    if (!best[n.ssid] || n.active || (!best[n.ssid].active && n.strength > best[n.ssid].strength)) best[n.ssid] = n
                }
                st.networks = Object.values(best).sort((a, b) => b.active - a.active || b.strength - a.strength)
            })
        })
    }
    function join(ssid, pw) {
        st.wifiBusy = true; st.wifiError = ""
        const cmd = pw ? ["nmcli", "--wait", "25", "device", "wifi", "connect", ssid, "password", pw] : ["sh", "-c", 'nmcli --wait 25 connection up id "$1" || nmcli --wait 25 device wifi connect "$1"', "sh", ssid]
        Sys.run(cmd, code => {
            st.wifiBusy = false
            if (code === 0) control.reset()
            else { st.wifiError = "Couldn't join. Check the password."; if (pw) Sys.run(["nmcli", "connection", "delete", "id", ssid]) }
            readNet(); readNetworks()
        })
    }
    function readBluetooth() {
        Sys.run(["sh", "-c", "ls /sys/class/bluetooth 2>/dev/null | head -1; bluetoothctl show 2>/dev/null | grep -c 'Powered: yes'"], (c, out) => {
            const l = out.trim().split("\n")
            st.hasBt = /hci/.test(l[0]); st.btOn = l[l.length - 1] === "1"
        })
    }
    // A scan takes a few seconds and nobody says when it is done, so look again for a while.
    Timer { id: rescan; property int left: 0; interval: 2000; repeat: true; onTriggered: {
        // The first request can be turned down when a scan has only just ended, so ask again while the list is empty.
        if (left % 3 === 0 && !st.networks.length) Sys.run(["nmcli", "device", "wifi", "rescan"], () => {})
        shell.readNetworks(); if (--left <= 0) stop() } }
    Timer { id: net; interval: 400; onTriggered: shell.readNet() }
    Process { running: true; command: ["nmcli", "monitor"]; stdout: SplitParser { onRead: net.restart() } }
    Component.onCompleted: {
        readNet(); readBluetooth()
        Sys.run(["powerprofilesctl", "get"], (c, o) => { if (c === 0) st.powerMode = o.trim() })
        Sys.run(["brightnessctl", "-m", "-c", "backlight"], (c, o) => { const f = o.split(","); if (c === 0 && f.length > 4) { st.hasBacklight = true; st.brightness = parseInt(f[3]) / 100 } })
        applyTheme()
        Quickshell.watchFiles = false   // an update replaces these files while they are in use
    }

    // Keep GTK, Flatpak and browser apps on the same light or dark theme.
    function applyTheme() {
        const d = Theme.dark
        Sys.run(["sh", "-c", 'g="gsettings set org.gnome.desktop.interface"; $g color-scheme "$1"; $g gtk-theme "$2"; $g icon-theme "$3"; $g font-name "Inter 10"; $g cursor-theme Adwaita', "sh",
                 d ? "prefer-dark" : "prefer-light", d ? "Adwaita-dark" : "Adwaita", d ? "Papirus-Dark" : "Papirus-Light"])
        Sys.run(["sh", "-c", '[ -e "$HOME/.local/share/orion/windows/system.reg" ] && exec nice /usr/lib/orion/orion-installer look'])
    }
    Connections { target: Theme; function onDarkChanged() { shell.applyTheme() } function onAccentChanged() { shell.applyTheme() } }

    function readRecent() {
        const seen = {}, out = []
        const add = (path, when) => { if (!seen[path] && Sys.exists(path) && !/\/\./.test(path)) { seen[path] = true; out.push({ path: path, at: when }) } }
        try { for (const r of JSON.parse(Sys.read("~/.local/state/orion/recent.json") || "[]")) add(r.path, new Date(r.at * 1000)) } catch (e) {}
        const xml = Sys.read("~/.local/share/recently-used.xbel"), re = /<bookmark href="(file:[^"]+)"[^>]*modified="([^"]+)"/g
        for (let m; (m = re.exec(xml));) add(Sys.localPath(m[1].replace(/&amp;/g, "&")), new Date(m[2]))
        out.sort((a, b) => b.at - a.at)
        st.recent = out.slice(0, 12).map(r => {
            const i = Sys.info(r.path), days = Math.floor((new Date().setHours(0, 0, 0, 0) - new Date(r.at).setHours(0, 0, 0, 0)) / 864e5)
            return { name: i.name, path: r.path, icon: i.icon, when: days <= 0 ? "Today at " + Theme.clock(r.at) : days === 1 ? "Yesterday" : Qt.formatDate(r.at, "d MMM") }
        })
    }

    // ── Session ──────────────────────────────────────────────────────────────
    function session(a) {
        st.panel = ""
        if (a === "lock" || a === "sleep") locker.locked = true
        if (a === "sleep") Sys.run(["systemctl", "suspend"])
        if (a === "logout") Sys.run(["sh", "-c", 'loginctl terminate-session "$XDG_SESSION_ID"'])
        if (a === "restart") Sys.run(["systemctl", "reboot"])
        if (a === "shutdown") Sys.run(["systemctl", "poweroff"])
    }
    Locker { id: locker; now: st.now; user: st.userName; live: shell.live; onPower: a => shell.session(a) }
    Loader { source: "Elevate.qml"; onStatusChanged: if (status === Loader.Error) Sys.launch(["lxpolkit"]) }

    // qs -p /usr/share/orion/shell ipc call orion <function>
    IpcHandler {
        target: "orion"
        function start(): void { st.toggle("start") }
        function panel(name: string): void { st.toggle(name) }
        function lock(): void { shell.session("lock") }
        function power(): void { st.toggle("power") }
        function volume(step: string): void {
            if (step === "mute") st.setMuted(!st.muted)
            else st.setVolume(Math.max(0, Math.min(1, st.volume + Number(step) / 100)))
            osd.flash(st.volIcon, st.muted ? 0 : st.volume)
        }
        function brightness(step: string): void { if (!st.hasBacklight) return; st.setBrightness(Math.max(0.05, Math.min(1, st.brightness + Number(step) / 100))); osd.flash("sun", st.brightness) }
        function media(key: string): void { st.mediaKey(key) }
        function state(): string { return JSON.stringify({ panel: st.panel, apps: st.apps.length, windows: st.windows.map(w => w.id), dock: st.dockItems.map(d => d.id), notes: st.notes.length, wired: st.wired, ssid: st.ssid, networks: st.networks.map(n => n.ssid) }) }
    }

    // ── Windows ──────────────────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: wall
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "orion-wallpaper"
            color: "#0e1118"
            Wallpaper { anchors.fill: parent }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: m => { st.panel = ""; if (m.button === Qt.RightButton) desk.show(m.x, m.y) } }
            PopMenu {
                id: desk
                parent: wall.contentItem
                items: [
                    { text: "Change wallpaper", icon: "image", run: () => Sys.launch(["orion-app", "settings", "look"]) },
                    { text: "Display settings", icon: "desktop", run: () => Sys.launch(["orion-app", "settings", "display"]) }, {},
                    { text: "Open Files", icon: "folder", run: () => Sys.launch(["orion-app", "files"]) },
                    { text: "Open Terminal", icon: "window", run: () => Sys.launch(["foot"]) }
                ]
            }
        }
    }
    PanelWindow {
        id: bar
        screen: shell.mainScreen
        anchors { top: true; left: true; right: true }
        implicitHeight: 30
        color: "transparent"
        WlrLayershell.namespace: "orion-bar"
        TopBar { anchors.fill: parent; st: st }
    }
    PanelWindow {
        id: dockWin
        screen: shell.mainScreen
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 340
        exclusiveZone: dock.autohide ? 0 : dock.base + 34
        color: "transparent"
        WlrLayershell.namespace: "orion-dock"
        mask: Region { item: dock.menuOpen ? dock : dock.hit }
        Dock { id: dock; anchors.fill: parent; st: st }
    }

    component Reveal: Item {
        property string name
        property real slide: 18
        property bool open: st.panel === name
        property int origin: Item.Top
        property real p: open ? 1 : 0
        // Opens with a soft landing, closes quickly and gets out of the way.
        Behavior on p { NumberAnimation { duration: open ? Theme.slow : Theme.fast; easing.type: open ? Easing.OutQuint : Easing.InQuad } }
        visible: p > 0
        opacity: Math.min(1, p * 1.6)
        scale: slide === 0 ? 1 : 0.965 + 0.035 * p
        transformOrigin: origin
        transform: Translate { y: (1 - p) * slide }
    }
    PanelWindow {
        id: sheet
        screen: shell.mainScreen
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        // Follows the panel itself: an item inside a hidden window never counts as visible.
        visible: ["start", "control", "calendar", "system"].includes(st.panel) || rs.p + rc.p + rk.p + rm.p > 0
        WlrLayershell.namespace: "orion-panel"
        WlrLayershell.keyboardFocus: st.panel !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        MouseArea { anchors.fill: parent; onClicked: st.panel = "" }
        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: st.panel = ""
            Reveal { id: rs; name: "start"; slide: 26; origin: Item.Bottom; width: start.width; height: start.height; anchors.horizontalCenter: parent.horizontalCenter; y: Math.max(10, parent.height - height - 6)
                StartMenu { id: start; st: st; height: Math.min(620, sheet.height - 20) } }
            Reveal { id: rc; name: "control"; slide: -16; origin: Item.TopRight; width: control.width; height: control.height; x: parent.width - width - 10; y: 10; ControlCenter { id: control; st: st } }
            Reveal { id: rk; name: "calendar"; slide: -16; origin: Item.TopRight; width: cal.width; height: cal.height; x: parent.width - width - 10; y: 10; CalendarPanel { id: cal; st: st } }
            Reveal { id: rm; name: "system"; slide: -16; origin: Item.TopLeft; width: sys.width; height: sys.height; x: 8; y: 8; SystemMenu { id: sys; st: st } }
        }
    }
    Connections {
        target: st
        function onPanelChanged() {
            if (st.panel === "start") { shell.readRecent(); Qt.callLater(start.reset) }
            if (st.panel === "control") { control.reset(); shell.readNet(); shell.readBluetooth() }
            if (st.panel === "calendar") cal.reset()
            if (st.panel === "power") Qt.callLater(powerView.reset)
        }
    }
    PanelWindow {
        screen: shell.mainScreen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: st.panel === "power" || rp.p > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "orion-power"
        WlrLayershell.keyboardFocus: st.panel === "power" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Reveal { id: rp; name: "power"; slide: 0; anchors.fill: parent; PowerView { id: powerView; anchors.fill: parent; st: st } }
    }
    PanelWindow {
        screen: shell.mainScreen
        anchors.bottom: true
        margins.bottom: 110
        implicitWidth: 290; implicitHeight: 90
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: osd.opacity > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "orion-osd"
        mask: Region {}
        Osd { id: osd; anchors.centerIn: parent }
    }

    // ── Notifications ────────────────────────────────────────────────────────
    NotificationServer {
        id: notifier
        actionsSupported: true; bodySupported: true; imageSupported: true; persistenceSupported: true
        onNotification: n => {
            if (n.appName !== "Orion" && /^Finishing system update/.test(n.summary)) return   // Android talking to itself while it starts
            n.tracked = true
            if (!st.dnd || n.urgency === NotificationUrgency.Critical) toasts.append({ note: shell.noteOf(n), key: n.id })
            while (toasts.count > 3) toasts.remove(0)
        }
    }
    ListModel { id: toasts; dynamicRoles: true }
    PanelWindow {
        screen: shell.mainScreen
        anchors { top: true; right: true }
        implicitWidth: 388; implicitHeight: 460
        exclusiveZone: 0
        color: "transparent"
        visible: toasts.count > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "orion-toast"
        mask: Region { item: stack }
        Column {
            id: stack
            x: 28; y: 12; spacing: 10
            move: Transition { NumberAnimation { property: "y"; duration: Theme.normal; easing.type: Easing.OutCubic } }
            Repeater {
                model: toasts
                Toast { required property int index; required property var model; st: shell.state; note: model.note; onExpired: toasts.remove(index) }
            }
        }
    }
}
