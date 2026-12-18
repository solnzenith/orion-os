import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui

AppWindow {
    id: win
    width: 1040; height: 680; minimumWidth: 760
    appTitle: "Store"; showTitle: false
    property string tab: "home"
    property string query: ""
    property var lists: ({})
    property var results: []
    property bool loading: false
    property string offline: ""
    property var app: null                 // open detail page
    property var jobs: ({})                // id -> {progress, stage, error}
    property var installed: ({})             // store or desktop id -> desktop id
    property var mine: []

    readonly property var cats: [["home", "Discover", "star"], ["Game", "Games", "play"], ["Network", "Internet", "globe"], ["Office", "Work", "file"], ["Graphics", "Graphics", "palette"], ["AudioVideo", "Music and video", "music"], ["Development", "Developer", "code"], ["Education", "Learning", "info"]]
    readonly property string catalog: "/usr/lib/orion/orion-catalog"
    readonly property var tools: [
        { id: "tool-claude-code", name: "Claude Code for Terminal", summary: "The command-line version. The Claude app has its own.", icon: "orion-terminal" },
        { id: "tool-codex", name: "Codex", summary: "OpenAI's coding assistant, in the terminal", icon: "orion-terminal" }]
    function realId(id) { return id.startsWith("winget:") ? installed[id.toLowerCase()] || id : id }
    function ask(args, ok) {
        loading = true
        Sys.run([catalog, ...args], (c, out) => {
            loading = false
            let r; try { r = JSON.parse(out.trim().split("\n").pop()) } catch (e) { r = { error: "The Store couldn't be opened. Try again." } }
            if (r.error) { if (app) app = Object.assign({}, app, { trouble: r.error }); else offline = r.error; return }
            offline = ""; ok(r)
        })
    }
    function put(k, v) { const l = Object.assign({}, lists); l[k] = v; lists = l }
    function load(t) {
        if (t === "mine") readMine()
        else if (!lists[t]) ask(["shelf", t], r => put(t, t === "Development" ? r.concat(tools) : r))
    }
    function search(q) {
        query = q; app = null
        if (!q.trim()) { results = []; return }
        ask(["search", q.trim()], r => { if (query === q) results = r.concat(tools.filter(a => a.name.toLowerCase().includes(q.trim().toLowerCase()))) })
    }
    function show(a) {
        if (a.id.startsWith("tool-")) return
        app = a
        ask(["show", a.id.slice(7)], d => { if (app && app.id === a.id) app = Object.assign({}, a, d, { id: a.id, icon: a.icon || d.icon }) })
    }
    function readMine() {
        Sys.run(["/usr/lib/orion/orion-installer", "apps"], (c, out) => {
            try { mine = JSON.parse(out).apps } catch (e) { mine = [] }
            const m = {}; for (const a of mine) { m[a.id] = a.id; if (a.winget) m["winget:" + a.winget.toLowerCase()] = a.id }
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
        work(a.id, ["winget", a.id.slice(7)])
    }
    Component.onCompleted: {
        readMine(); load("home")
        const a = Sys.args, s = a.indexOf("--search"), d = a.indexOf("--app")
        if (s >= 0) search(a[s + 1])
        if (d >= 0) show({ id: a[d + 1].includes(":") ? a[d + 1] : "winget:" + a[d + 1], name: a[d + 1], summary: "", icon: "" })
    }

    bar: Component { Item {
        IconBtn { x: 168; anchors.verticalCenter: parent.verticalCenter; icon: "left"; tip: "Back"; visible: win.app !== null; onClicked: win.app = null }
        Field { anchors.centerIn: parent; width: 380; implicitHeight: 30; icon: "search"; placeholderText: "Search thousands of apps"; onAccepted: win.search(text); Component.onCompleted: { const s = Sys.args.indexOf("--search"); if (s >= 0) text = Sys.args[s + 1]; forceActiveFocus() } onTextChanged: if (!text) win.search("") }
        Spinner { visible: win.loading; size: 18; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } }
    } }

    Rectangle {
        x: 8; width: 188; y: -34; height: parent.height + 26; radius: 10; color: Theme.side; z: -1
        Column { x: 6; y: 42; width: parent.width - 12; spacing: 1
            Repeater { model: win.cats; NavItem { required property var modelData; icon: modelData[2]; text: modelData[1]; active: win.tab === modelData[0] && !win.query; onClicked: win.pick(modelData[0]) } }
            Item { width: 1; height: 10 }
            NavItem { icon: "check"; text: "Installed"; active: win.tab === "mine"; onClicked: win.pick("mine") }
        }
    }
    function pick(t) { query = ""; results = []; app = null; tab = t; load(t); page.contentY = 0 }

    component GetBtn: Item {
        id: g
        property var a
        readonly property var j: win.jobs[a.id] || null
        readonly property bool have: !!(win.installed[a.id.toLowerCase()] || win.installed[win.realId(a.id)])
        readonly property bool no: !!a.blocked && !have
        implicitWidth: 84; implicitHeight: 32
        Btn { anchors.fill: parent; visible: !g.no && (!g.j || !!g.j.error); text: g.have ? "Open" : g.j ? "Retry" : "Get"; primary: !g.have && win.app !== null; soft: !g.have; implicitHeight: 32; onClicked: g.have ? Sys.launch(["gtk-launch", win.realId(g.a.id)]) : win.install(g.a) }
        Label { visible: g.no; anchors.centerIn: parent; text: "Doesn't run"; dim: true; font.pixelSize: 12 }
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
        scale: ch.pressed ? 0.985 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        AppArt { x: 13; anchors.verticalCenter: parent.verticalCenter; size: 48; name: c.a.name; icon: c.a.icon || "" }
        Column { x: 76; width: parent.width - 76 - 106; anchors.verticalCenter: parent.verticalCenter; spacing: 3
            Row { spacing: 7; width: parent.width
                Label { width: Math.min(implicitWidth, parent.width - (os.visible ? os.width + 7 : 0)); text: c.a.name; font.pixelSize: 14; font.weight: Font.DemiBold }
                Badge { id: os; text: c.a.os || ""; anchors.verticalCenter: parent.verticalCenter } }
            Label { width: parent.width; text: win.jobs[c.a.id] && win.jobs[c.a.id].error ? win.jobs[c.a.id].error : c.a.blocked || c.a.summary; color: win.jobs[c.a.id] && win.jobs[c.a.id].error ? Theme.bad : Theme.dim; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2 } }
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
            Shelf { visible: win.query !== ""; title: win.results.length ? "Results for “" + win.query + "”" : win.loading ? "Searching" : "Nothing found for “" + win.query + "”"; apps: win.results }
            Column {
                visible: !win.query && win.tab === "home"; width: parent.width; spacing: 12
                Label { text: "Apps, straight from their makers"; font.pixelSize: 22; font.weight: Font.Bold; height: 34 }
                Label { width: parent.width; dim: true; wrapMode: Text.Wrap; lineHeight: 1.3; text: "One click downloads and installs the app's own Windows version. An .exe or .msi from any website works the same way: open it. Games with strict anti-cheat and apps that need their own drivers don't work." }
                Shelf { title: ""; apps: win.lists.home || [] }
            }
            Shelf { visible: !win.query && !["home", "mine"].includes(win.tab); title: (win.cats.find(c => c[0] === win.tab) || ["", ""])[1]; apps: win.lists[win.tab] || [] }
            Column {
                visible: !win.query && win.tab === "mine"; width: parent.width; spacing: 10
                Label { text: "Installed"; font.pixelSize: 18; font.weight: Font.DemiBold; height: 30 }
                Label { visible: !win.mine.length; text: "Apps you install will be listed here."; dim: true }
                Card { visible: win.mine.length > 0; width: parent.width
                    Repeater { model: win.mine
                        SettingRow { id: mr; required property var modelData; image: modelData.icon || "orion-install"; title: modelData.name; note: win.jobs[modelData.id] ? win.jobs[modelData.id].error || win.jobs[modelData.id].stage : { windows: "Windows app", android: "Android app", java: "Java app" }[modelData.kind] || "App"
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
                AppArt { size: 92; name: win.app ? win.app.name : ""; icon: win.app ? win.app.icon : "" }
                Column { x: 112; width: parent.width - 230; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Row { spacing: 10; width: parent.width
                        Label { text: win.app ? win.app.name : ""; font.pixelSize: 26; font.weight: Font.Bold; width: Math.min(implicitWidth, parent.width - 70) }
                        Badge { text: win.app ? win.app.os || "" : ""; anchors.verticalCenter: parent.verticalCenter } }
                    Label { width: parent.width; text: win.app ? win.app.summary : ""; dim: true; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    Label { width: parent.width; visible: text !== ""; text: win.app ? [win.app.dev, win.app.version, win.app.size ? Theme.size(win.app.size) : ""].filter(s => s).join("  ·  ") : ""; dim: true; font.pixelSize: 12 } }
                GetBtn { visible: win.app !== null; a: win.app || ({ id: "" }); implicitWidth: 100; implicitHeight: 36; anchors { right: parent.right; verticalCenter: parent.verticalCenter } }
            }
            Label { readonly property string why: !win.app ? "" : win.jobs[win.app.id] && win.jobs[win.app.id].error ? win.jobs[win.app.id].error : win.app.blocked || win.app.trouble || ""; visible: why !== ""; text: why; color: Theme.bad; width: parent.width; wrapMode: Text.Wrap }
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
