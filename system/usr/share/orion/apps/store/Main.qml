import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui

AppWindow {
    id: win
    width: 1040; height: 680; minimumWidth: 760
    appTitle: "Store"; showTitle: false
    readonly property string api: "https://flathub.org/api/v2/"
    property string tab: "home"
    property string query: ""
    property var lists: ({})
    property var results: []
    property bool loading: false
    property string offline: ""
    property var app: null                 // open detail page
    property var jobs: ({})                // id -> {progress, stage, error}
    property var installed: ({})
    property var mine: []

    readonly property var cats: [["home", "Discover", "star"], ["Game", "Games", "play"], ["Network", "Internet", "globe"], ["Office", "Work", "file"], ["Graphics", "Graphics", "palette"], ["AudioVideo", "Music and video", "music"], ["Development", "Developer", "window"], ["Education", "Learning", "info"]]
    readonly property var winApps: [
        { id: "win:discord", name: "Discord", summary: "Chat, voice and video", icon: "orion-windows", file: "DiscordSetup.exe", url: "https://discord.com/api/downloads/distributions/app/installers/latest?channel=stable&platform=win&arch=x64" },
        { id: "win:spotify", name: "Spotify", summary: "Music and podcasts", icon: "orion-windows", file: "SpotifySetup.exe", url: "https://download.scdn.co/SpotifySetup.exe" },
        { id: "win:steam", name: "Steam", summary: "PC games", icon: "orion-windows", file: "SteamSetup.exe", url: "https://cdn.akamai.steamstatic.com/client/installer/SteamSetup.exe" },
        { id: "win:telegram", name: "Telegram", summary: "Fast messaging", icon: "orion-windows", file: "TelegramSetup.exe", url: "https://telegram.org/dl/desktop/win64" },
        { id: "win:epic", name: "Epic Games", summary: "PC games", icon: "orion-windows", file: "EpicGamesLauncherInstaller.msi", url: "https://launcher-public-service-prod06.ol.epicgames.com/launcher/api/installer/download/EpicGamesLauncherInstaller.msi" }]

    readonly property var tools: [
        { id: "tool-claude-code", name: "Claude Code", summary: "Anthropic's coding assistant, in the terminal", icon: "orion-terminal" },
        { id: "tool-codex", name: "Codex", summary: "OpenAI's coding assistant, in the terminal", icon: "orion-terminal" }]
    function realId(id) { return id.startsWith("win:") ? "win-" + id.slice(4) : id.startsWith("apk:") ? "waydroid." + id.slice(4) : id }
    function extras(q) { q = q.trim().toLowerCase(); return q.length < 2 ? [] : tools.concat(winApps).filter(a => a.name.toLowerCase().includes(q)).map(a => a.id.startsWith("win:") ? Object.assign({}, a, { summary: a.summary + " (Windows version)" }) : a) }
    function get(url, ok, body) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            loading = false
            if (x.status === 200) { offline = ""; try { ok(JSON.parse(x.responseText)) } catch (e) { console.warn("store:", e) } }
            else offline = "The Store can't be reached. Check your internet connection."
        }
        loading = true
        x.open(body ? "POST" : "GET", url)
        if (body) x.setRequestHeader("Content-Type", "application/json")
        x.send(body ? JSON.stringify(body) : undefined)
    }
    function tidy(h) { return { id: h.app_id || h.id, name: h.name, summary: h.summary || "", icon: h.icon || "", dev: h.developer_name || "", verified: !!h.verification_verified } }
    function put(k, v) { const l = Object.assign({}, lists); l[k] = v; lists = l }
    function load(t) {
        if (t === "home") { for (const k of ["trending", "popular", "recently-updated"]) if (!lists[k]) get(api + "collection/" + k + "?page=1&per_page=12", r => put(k, r.hits.map(tidy))) }
        else if (t === "android") { if (!lists.android) droid("") }
        else if (t === "mine") readMine()
        else if (t !== "windows" && !lists[t]) get(api + "collection/category/" + t + "?page=1&per_page=48", r => put(t, r.hits.map(tidy)))
    }
    function droid(q) { get("https://search.f-droid.org/api/search_apps?q=" + encodeURIComponent(q || "simple"), r => put("android", r.apps.slice(0, 30).map(a => ({ id: "apk:" + a.url.split("/").pop(), name: a.name, summary: a.summary, icon: a.icon })))) }
    function search(q) {
        query = q; app = null
        if (!q.trim()) { results = []; return }
        if (tab === "android") return droid(q)
        get(api + "search", r => { if (query === q) results = extras(q).concat(r.hits.slice(0, 40).map(tidy)) }, { query: q.trim() })
    }
    function show(a) {
        if (a.id.includes(":") || a.id.startsWith("tool-")) return
        app = a
        get(api + "appstream/" + a.id, d => {
            const shots = (d.screenshots || []).map(s => { const z = s.sizes.slice().sort((p, q) => p.width - q.width); return (z.find(v => Number(v.width) >= 700) || z[z.length - 1]).src })
            if (app && app.id === a.id) app = Object.assign({}, app, { name: d.name, summary: d.summary, dev: d.developer_name || "", icon: app.icon || d.icon || "", about: String(d.description || "").replace(/<li>/g, "• ").replace(/<\/(p|li|ul)>/g, "\n").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\n{3,}/g, "\n\n").trim(), shots: shots, version: d.releases && d.releases[0] ? d.releases[0].version : "", license: d.project_license || "" })
            get(api + "summary/" + a.id, s => { if (app && app.id === a.id) app = Object.assign({}, app, { size: s.download_size }) })
        })
    }
    function readMine() {
        Sys.run(["/usr/lib/orion/orion-installer", "apps"], (c, out) => {
            try { mine = JSON.parse(out).apps } catch (e) { mine = [] }
            const m = {}; for (const a of mine) m[a.id] = true
            installed = m
        })
    }
    function job(id, v) { const j = Object.assign({}, jobs); v ? j[id] = v : delete j[id]; jobs = j }
    function work(id, cmd) {
        job(id, { progress: -1, stage: "Starting" })
        Sys.stream(["/usr/lib/orion/orion-installer", ...cmd], line => {
            let r; try { r = JSON.parse(line) } catch (e) { return }
            if (r.stage) job(id, { progress: r.progress, stage: r.stage })
            if (r.error) job(id, { error: r.error })
            if (r.done) { job(id, null); readMine() }
        }, () => { if (jobs[id] && !jobs[id].error) job(id, null) })
    }
    function install(a) {
        if (a.id.startsWith("tool-")) return work(a.id, ["tool", a.id.slice(5)])
        if (a.id.startsWith("win:")) return work(a.id, ["fetch", a.url, a.file])
        if (a.id.startsWith("apk:")) {
            const p = a.id.slice(4); job(a.id, { progress: -1, stage: "Finding the latest version" })
            return get("https://f-droid.org/api/v1/packages/" + p, r => work(a.id, ["fetch", "https://f-droid.org/repo/" + p + "_" + r.suggestedVersionCode + ".apk", p + ".apk"]))
        }
        work(a.id, ["flathub", a.id, a.name])
    }
    Component.onCompleted: {
        readMine(); load("home")
        const a = Sys.args, s = a.indexOf("--search"), d = a.indexOf("--app")
        if (s >= 0) search(a[s + 1])
        if (d >= 0) show({ id: a[d + 1], name: a[d + 1], summary: "", icon: "" })
    }

    bar: Component { Item {
        IconBtn { x: 168; anchors.verticalCenter: parent.verticalCenter; icon: "left"; tip: "Back"; visible: win.app !== null; onClicked: win.app = null }
        Field { anchors.centerIn: parent; width: 380; implicitHeight: 30; icon: "search"; placeholderText: win.tab === "android" ? "Search Android apps" : "Search thousands of apps"; onAccepted: win.search(text); Component.onCompleted: { const s = Sys.args.indexOf("--search"); if (s >= 0) text = Sys.args[s + 1]; forceActiveFocus() } onTextChanged: if (!text) win.search("") }
        Spinner { visible: win.loading; size: 18; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } }
    } }

    Rectangle {
        x: 8; width: 188; y: -34; height: parent.height + 26; radius: 10; color: Theme.side; z: -1
        Column { x: 6; y: 42; width: parent.width - 12; spacing: 1
            Repeater { model: win.cats; NavItem { required property var modelData; icon: modelData[2]; text: modelData[1]; active: win.tab === modelData[0] && !win.query; onClicked: win.pick(modelData[0]) } }
            Item { width: 1; height: 10 }
            NavItem { icon: "window"; text: "Windows apps"; active: win.tab === "windows"; onClicked: win.pick("windows") }
            NavItem { icon: "phone"; text: "Android apps"; active: win.tab === "android"; onClicked: win.pick("android") }
            Item { width: 1; height: 10 }
            NavItem { icon: "check"; text: "Installed"; active: win.tab === "mine"; onClicked: win.pick("mine") }
        }
    }
    function pick(t) { query = ""; results = []; app = null; tab = t; load(t); page.contentY = 0 }

    component GetBtn: Item {
        id: g
        property var a
        readonly property var j: win.jobs[a.id] || null
        readonly property bool have: !!win.installed[win.realId(a.id)]
        implicitWidth: 84; implicitHeight: 32
        Btn { anchors.fill: parent; visible: !g.j || !!g.j.error; text: g.have ? "Open" : g.j ? "Retry" : "Get"; primary: !g.have; implicitHeight: 32; onClicked: g.have ? Sys.launch(["gtk-launch", win.realId(g.a.id)]) : win.install(g.a) }
        Column { visible: !!g.j && !g.j.error; anchors.centerIn: parent; width: parent.width; spacing: 5
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; dim: true; text: g.j && g.j.progress >= 0 ? Math.round(g.j.progress * 100) + "%" : "Working" }
            Meter { width: parent.width; height: 4; value: g.j ? g.j.progress : 0 } }
    }
    component AppCard: Rectangle {
        id: c
        property var a
        height: 78; radius: 12
        color: ch.containsMouse ? Theme.hover : Theme.surface; border.color: Theme.line
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        MouseArea { id: ch; anchors.fill: parent; hoverEnabled: true; onClicked: win.show(c.a) }
        AppIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; size: 50; name: c.a.icon || "orion-install" }
        Column { x: 76; width: parent.width - 76 - 106; anchors.verticalCenter: parent.verticalCenter; spacing: 3
            Label { width: parent.width; text: c.a.name; font.pixelSize: 14; font.weight: Font.DemiBold }
            Label { width: parent.width; text: win.jobs[c.a.id] && win.jobs[c.a.id].error ? win.jobs[c.a.id].error : c.a.summary; color: win.jobs[c.a.id] && win.jobs[c.a.id].error ? Theme.bad : Theme.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2 } }
        GetBtn { a: c.a; anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter } }
    }
    component Shelf: Column {
        id: sh
        property string title
        property var apps: []
        width: parent ? parent.width : 0; spacing: 10
        Label { text: sh.title; font.pixelSize: 18; font.weight: Font.DemiBold; height: 30; visible: sh.title !== "" }
        Grid {
            id: gr
            readonly property int n: Math.max(1, Math.floor(sh.width / 290))
            columns: n; spacing: 10
            Repeater { model: sh.apps; AppCard { required property var modelData; a: modelData; width: (sh.width - (gr.n - 1) * 10) / gr.n } }
        }
        Item { width: 1; height: 14 }
    }

    Scroll {
        id: page
        x: 204; width: parent.width - x - 8; height: parent.height - 8
        visible: win.app === null
        Column {
            x: 12; width: parent.width - 28
            Rectangle {
                visible: win.offline !== "" && win.tab !== "mine"; width: parent.width; height: 60; radius: 12; color: Theme.surface; border.color: Theme.line
                Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "wifi0"; color: Theme.warn }
                Label { x: 50; height: 60; text: win.offline }
                Btn { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "Try again"; onClicked: win.query ? win.search(win.query) : win.load(win.tab) }
            }
            Shelf { visible: win.query !== "" && win.tab !== "android"; title: win.results.length ? "Results for “" + win.query + "”" : win.loading ? "Searching" : "No apps found for “" + win.query + "”"; apps: win.results }
            Column {
                visible: !win.query && win.tab === "home"; width: parent.width
                Shelf { visible: apps.length > 0; title: "Trending now"; apps: (win.lists.trending || []).slice(0, 6) }
                Shelf { visible: apps.length > 0; title: "Most popular"; apps: win.lists.popular || [] }
                Shelf { visible: apps.length > 0; title: "Fresh updates"; apps: win.lists["recently-updated"] || [] }
            }
            Column {
                visible: !win.query && win.tab === "Development"; width: parent.width; spacing: 8
                Shelf { title: "Coding assistants"; apps: win.tools }
            }
            Shelf { visible: !win.query && !["home", "windows", "android", "mine"].includes(win.tab); title: (win.cats.find(c => c[0] === win.tab) || ["", ""])[1]; apps: win.lists[win.tab] || [] }
            Column {
                visible: !win.query && win.tab === "windows"; width: parent.width; spacing: 12
                Label { text: "Windows apps"; font.pixelSize: 18; font.weight: Font.DemiBold; height: 30 }
                Label { width: parent.width; dim: true; wrapMode: Text.Wrap; lineHeight: 1.3; text: "Download any .exe or .msi from its website and open it, the same as on Windows. These are a few to start with, straight from their makers. Most apps work. Games with strict anti-cheat and apps that need their own drivers usually don't." }
                Shelf { title: ""; apps: win.winApps }
            }
            Column {
                visible: win.tab === "android"; width: parent.width; spacing: 12
                Label { text: "Android apps"; font.pixelSize: 18; font.weight: Font.DemiBold; height: 30 }
                Label { width: parent.width; dim: true; wrapMode: Text.Wrap; lineHeight: 1.3; text: "Open any .apk file to install it, or pick a free app from F-Droid here. The first one also downloads Android, about 1 GB." }
                Shelf { title: ""; apps: win.lists.android || [] }
            }
            Column {
                visible: !win.query && win.tab === "mine"; width: parent.width; spacing: 10
                Label { text: "Installed"; font.pixelSize: 18; font.weight: Font.DemiBold; height: 30 }
                Label { visible: !win.mine.length; text: "Apps you install will be listed here."; dim: true }
                Card { visible: win.mine.length > 0; width: parent.width
                    Repeater { model: win.mine
                        SettingRow { id: mr; required property var modelData; image: modelData.icon || "orion-install"; title: modelData.name; note: win.jobs[modelData.id] ? win.jobs[modelData.id].error || win.jobs[modelData.id].stage : { windows: "Windows app", android: "Android app", flatpak: "From the Store", appimage: "AppImage", java: "Java app", tool: "Coding assistant", system: "Linux package" }[modelData.kind] || ""
                            Row { spacing: 6; Btn { text: "Open"; implicitHeight: 30; onClicked: Sys.launch(["gtk-launch", mr.modelData.id]) } Btn { text: "Remove"; danger: true; implicitHeight: 30; busy: !!win.jobs[mr.modelData.id] && !win.jobs[mr.modelData.id].error; onClicked: { gone.target = mr.modelData; gone.open() } } } } } }
            }
        }
    }
    Sheet { id: gone; property var target: null; title: "Remove " + (target ? target.name : "") + "?"; body: "Its settings may stay in your home folder."; okText: "Remove"; danger: true; onAccepted: win.work(target.id, ["remove", target.id]) }

    // Detail page
    Scroll {
        x: 204; width: parent.width - x - 8; height: parent.height - 8
        visible: win.app !== null
        Column {
            x: 20; width: parent.width - 44; spacing: 18
            Item { width: 1; height: 4 }
            Item {
                width: parent.width; height: 96
                AppIcon { size: 92; name: win.app ? win.app.icon : "" }
                Column { x: 112; width: parent.width - 230; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Label { width: parent.width; text: win.app ? win.app.name : ""; font.pixelSize: 26; font.weight: Font.Bold }
                    Label { width: parent.width; text: win.app ? win.app.summary : ""; dim: true; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    Label { width: parent.width; visible: text !== ""; text: win.app ? [win.app.dev, win.app.version, win.app.size ? Theme.size(win.app.size) : ""].filter(s => s).join("  ·  ") : ""; dim: true; font.pixelSize: 12 } }
                GetBtn { visible: win.app !== null; a: win.app || ({ id: "" }); implicitWidth: 100; implicitHeight: 36; anchors { right: parent.right; verticalCenter: parent.verticalCenter } }
            }
            Label { visible: !!(win.app && win.jobs[win.app.id] && win.jobs[win.app.id].error); text: visible ? win.jobs[win.app.id].error : ""; color: Theme.bad; width: parent.width; wrapMode: Text.Wrap }
            ListView {
                visible: !!(win.app && win.app.shots && win.app.shots.length); width: parent.width; height: 270; orientation: ListView.Horizontal; spacing: 12; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: win.app ? win.app.shots || [] : []
                delegate: Rectangle { required property string modelData; width: im.status === Image.Ready ? im.implicitWidth * 270 / im.implicitHeight : 420; height: 270; radius: 10; color: Theme.surface; Image { id: im; anchors.fill: parent; source: modelData; asynchronous: true; fillMode: Image.PreserveAspectFit } Spinner { visible: im.status === Image.Loading; anchors.centerIn: parent } }
            }
            Label { width: parent.width; text: win.app ? win.app.about || "" : ""; wrapMode: Text.Wrap; lineHeight: 1.4; font.pixelSize: 14; maximumLineCount: 400; verticalAlignment: Text.AlignTop }
            Item { width: 1; height: 20 }
        }
    }
}
