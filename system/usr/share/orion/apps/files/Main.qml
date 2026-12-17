import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui

AppWindow {
    id: win
    appTitle: here === Sys.home ? "Home" : here.split("/").pop() || "This PC"
    showTitle: false
    width: 960; height: 620

    property string here: Sys.home
    property var back: []
    property var fwd: []
    property var items: []
    property var sel: ({})
    property int anchorIdx: -1
    property bool hidden: false
    property bool grid: Sys.settings.filesGrid === undefined ? true : Sys.settings.filesGrid
    property string query: ""
    property string sortKey: "name"
    property var clip: ({ mode: "", paths: [] })
    property string status: ""
    readonly property bool trash: here === trashDir
    readonly property string trashDir: Sys.home + "/.local/share/Trash/files"
    readonly property var picked: items.filter(i => sel[i.path])
    readonly property var shown: {
        let l = items.filter(i => !query || i.name.toLowerCase().includes(query.toLowerCase()))
        if (sortKey === "size") l = l.slice().sort((a, b) => b.dir - a.dir || b.size - a.size)
        if (sortKey === "modified") l = l.slice().sort((a, b) => b.dir - a.dir || b.modified - a.modified)
        if (sortKey === "kind") l = l.slice().sort((a, b) => b.dir - a.dir || a.kind.localeCompare(b.kind) || a.name.localeCompare(b.name))
        return l
    }
    readonly property var places: [["home", "Home", Sys.home], ["desktop", "Desktop", Sys.home + "/Desktop"], ["file", "Documents", Sys.home + "/Documents"], ["download", "Downloads", Sys.home + "/Downloads"],
        ["image", "Pictures", Sys.home + "/Pictures"], ["music", "Music", Sys.home + "/Music"], ["video", "Videos", Sys.home + "/Videos"], ["trash", "Trash", trashDir]]
    property var drives: []

    Component.onCompleted: {
        const a = Sys.args[0] ? Sys.localPath(Sys.args[0]) : ""
        if (a && Sys.exists(a)) here = Sys.info(a).dir ? a : Sys.info(a).parent
        load(); readDrives()
    }
    function load() { items = Sys.list(here, hidden); sel = {}; anchorIdx = -1; readSpace() }
    function go(p) { if (p === here) return load(); back = back.concat(here); fwd = []; here = p; query = ""; load() }
    function step(dir) {
        const from = dir < 0 ? back : fwd
        if (!from.length) return
        const to = from[from.length - 1]
        if (dir < 0) { back = back.slice(0, -1); fwd = fwd.concat(here) } else { fwd = fwd.slice(0, -1); back = back.concat(here) }
        here = to; load()
    }
    function up() { const i = here.lastIndexOf("/"); if (here !== "/") go(i <= 0 ? "/" : here.slice(0, i)) }
    function openItem(i) { i.dir ? go(i.path) : Sys.launch(["orion-open", i.path]) }
    function esc(text, code, o, e) { status = code ? (e || "That didn't work.").trim().split("\n").pop() : text; load(); wipe.restart() }
    function readSpace() { Sys.run(["df", "-B1", "--output=avail", here], (c, o) => { const n = Number(o.trim().split("\n").pop()); if (n) space.text = Theme.size(n) + " free" }) }
    function readDrives() {
        Sys.run(["lsblk", "-J", "-b", "-o", "PATH,LABEL,SIZE,MOUNTPOINT,FSTYPE,TYPE,HOTPLUG"], (c, o) => {
            const out = [["drive", "This PC", "/", "", true]]
            const walk = n => { if (n.fstype && !/swap|squashfs|iso9660/.test(n.fstype) && n.mountpoint !== "/" && !/^\/(boot|run\/live)/.test(n.mountpoint || "")) out.push(["drive", n.label || Theme.size(n.size) + " drive", n.mountpoint || "", n.path, !!n.hotplug]); (n.children || []).forEach(walk) }
            try { JSON.parse(o).blockdevices.forEach(walk) } catch (e) {}
            drives = out
        })
    }
    function openDrive(d) {
        if (d[2]) return go(d[2])
        Sys.run(["udisksctl", "mount", "-b", d[3]], (c, o, e) => { const m = /at (.+?)\.?\s*$/.exec(o); if (m) go(m[1]); else { status = "Couldn't open that drive."; wipe.restart() } readDrives() })
    }
    function paste() {
        if (!clip.paths.length) return
        const cut = clip.mode === "cut", n = clip.paths.length
        status = (cut ? "Moving " : "Copying ") + n + (n > 1 ? " items…" : " item…")
        Sys.run([cut ? "mv" : "cp", ...(cut ? ["-n"] : ["-r", "--backup=numbered"]), "-t", here, "--", ...clip.paths], (c, o, e) => esc((cut ? "Moved " : "Copied ") + n + (n > 1 ? " items" : " item"), c, o, e))
        if (cut) clip = { mode: "", paths: [] }
    }
    function bin() { const p = picked.map(i => i.path); if (p.length) trash ? purge.open() : Sys.run(["gio", "trash", "--", ...p], (c, o, e) => esc("Moved to Trash", c, o, e)) }
    function selectAll() { const s = {}; for (const i of shown) s[i.path] = true; sel = s }
    function click(item, i, m) {
        const s = m.modifiers & Qt.ControlModifier ? Object.assign({}, sel) : {}
        if (m.modifiers & Qt.ShiftModifier && anchorIdx >= 0) for (let k = Math.min(i, anchorIdx); k <= Math.max(i, anchorIdx); k++) s[shown[k].path] = true
        else { m.modifiers & Qt.ControlModifier && s[item.path] ? delete s[item.path] : s[item.path] = true; anchorIdx = i }
        sel = s
    }
    function context(item, x, y) {
        if (item && !sel[item.path]) sel = { [item.path]: true }
        const n = picked.length, one = n === 1 ? picked[0] : null, arc = one && /zip|compressed|tar|7z|rar/.test(one.mime)
        menu.items = trash ? (item ? [{ text: "Restore", icon: "undo", run: () => Sys.run(["orion-restore", ...picked.map(i => i.name)], (c, o, e) => esc("Restored", c, o, e)) }, { text: "Delete forever", icon: "trash", danger: true, run: () => purge.open() }] : [{ text: "Empty Trash", icon: "trash", danger: true, enabled: items.length > 0, run: () => { selectAll(); purge.open() } }])
        : item ? [
            { text: "Open", icon: "folder", enabled: !!one, run: () => openItem(one) },
            ...(arc ? [{ text: "Extract here", icon: "download", run: () => { status = "Extracting…"; const d = one.path.replace(/(\.tar)?\.[^.\/]+$/, ""); Sys.run(["sh", "-c", 'mkdir -p "$2" && bsdtar -xf "$1" -C "$2"', "sh", one.path, d], (c, o, e) => esc("Extracted", c, o, e)) } }] : []),
            {}, { text: "Cut", icon: "cut", run: () => clip = { mode: "cut", paths: picked.map(i => i.path) } }, { text: "Copy", icon: "copy", run: () => clip = { mode: "copy", paths: picked.map(i => i.path) } },
            { text: "Copy path", icon: "file", enabled: !!one, run: () => Sys.copy(one.path) }, { text: "Compress to ZIP", icon: "save", run: () => { status = "Compressing…"; Sys.run(["sh", "-c", 'cd "$1"; o="$2"; shift 2; bsdtar -a -cf "$o" -- "$@"', "sh", here, (one ? one.name : "Archive") + ".zip", ...picked.map(i => i.name)], (c, o, e) => esc("Compressed", c, o, e)) } },
            {}, { text: "Rename", icon: "edit", enabled: !!one, run: () => { rename.value = one.name; rename.open() } }, { text: "Move to Trash", icon: "trash", danger: true, run: bin }]
        : [{ text: "New folder", icon: "folder", run: () => { mk.value = "New folder"; mk.open() } }, { text: "New text file", icon: "file", run: () => { mkf.value = "Untitled.txt"; mkf.open() } }, {},
            { text: "Paste", icon: "paste", enabled: clip.paths.length > 0, run: paste }, { text: "Select all", icon: "check", run: selectAll }, { text: hidden ? "Hide hidden files" : "Show hidden files", icon: "info", run: () => { hidden = !hidden; load() } }, {},
            { text: "Open in Terminal", icon: "window", run: () => Sys.launch(["foot", "-D", here], here) }]
        menu.show(x, y)
    }

    bar: Component {
        Item {
            Row {
                x: 168; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                IconBtn { size: 30; icon: "left"; tip: "Back"; enabled: win.back.length > 0; onClicked: win.step(-1) }
                IconBtn { size: 30; icon: "right"; tip: "Forward"; enabled: win.fwd.length > 0; onClicked: win.step(1) }
                IconBtn { size: 30; icon: "arrowup"; tip: "Up one folder"; enabled: win.here !== "/"; onClicked: win.up() }
            }
            Row {
                x: 272; anchors.verticalCenter: parent.verticalCenter; clip: true; width: parent.width - x - 290
                Repeater {
                    model: { const p = win.here.split("/").filter(s => s); const h = Sys.home.split("/").filter(s => s).length; return win.here.startsWith(Sys.home) ? [["Home", Sys.home]].concat(p.slice(h).map((s, i) => [s, "/" + p.slice(0, h + i + 1).join("/")])) : [["This PC", "/"]].concat(p.map((s, i) => [s, "/" + p.slice(0, i + 1).join("/")])) }
                    Row {
                        id: cr
                        required property int index
                        required property var modelData
                        Icon { visible: cr.index > 0; name: "right"; size: 13; color: Theme.faint; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle { width: Math.min(cl.implicitWidth, 150) + 14; height: 26; radius: 6; color: cm.containsMouse ? Theme.hover : "transparent"
                            Label { id: cl; x: 7; width: parent.width - 14; height: 26; text: cr.modelData[0]; font.weight: Font.Medium }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: win.go(cr.modelData[1]) } }
                    }
                }
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                IconBtn { size: 30; icon: win.grid ? "rows" : "grid"; tip: win.grid ? "Show as list" : "Show as icons"; onClicked: Sys.setSetting("filesGrid", !win.grid) }
                Field { width: 230; implicitHeight: 30; icon: "search"; placeholderText: "Search this folder"; text: win.query; onTextEdited: win.query = text; Keys.onEscapePressed: win.query = "" }
            }
        }
    }

    Rectangle {
        x: 8; width: 172; y: -34; height: parent.height + 26; radius: 10; color: Theme.side; z: -1
        Column {
            x: 6; y: 42; width: parent.width - 12; spacing: 1
            Repeater { model: win.places; NavItem { required property var modelData; icon: modelData[0]; text: modelData[1]; active: win.here === modelData[2]; onClicked: win.go(modelData[2]) } }
            Label { text: "Drives"; dim: true; font.pixelSize: 11; x: 11; height: 30; verticalAlignment: Text.AlignBottom; bottomPadding: 5 }
            Repeater { model: win.drives; NavItem { required property var modelData; icon: modelData[0]; text: modelData[1]; active: modelData[2] !== "" && win.here === modelData[2]; onClicked: win.openDrive(modelData) } }
        }
    }

    Item {
        id: area
        x: 188; width: parent.width - x - 8; height: parent.height - 36
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            const c = e.modifiers & Qt.ControlModifier; e.accepted = true
            if (c && e.key === Qt.Key_C) win.clip = { mode: "copy", paths: win.picked.map(i => i.path) }
            else if (c && e.key === Qt.Key_X) win.clip = { mode: "cut", paths: win.picked.map(i => i.path) }
            else if (c && e.key === Qt.Key_V) win.paste()
            else if (c && e.key === Qt.Key_A) win.selectAll()
            else if (e.key === Qt.Key_Delete) win.bin()
            else if (e.key === Qt.Key_F2 && win.picked.length === 1) { rename.value = win.picked[0].name; rename.open() }
            else if (e.key === Qt.Key_F5) win.load()
            else if (e.key === Qt.Key_Backspace) win.up()
            else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && win.picked.length === 1) win.openItem(win.picked[0])
            else e.accepted = false
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressed: area.forceActiveFocus(); onClicked: m => { win.sel = {}; if (m.button === Qt.RightButton) win.context(null, m.x + area.x, m.y) } }

        component Hit: MouseArea {
            required property var it
            required property int at
            anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: area.forceActiveFocus()
            onClicked: m => { if (m.button === Qt.RightButton) { const p = mapToItem(area.parent, m.x, m.y); win.context(it, p.x, p.y) } else win.click(it, at, m) }
            onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.openItem(it) }
        }
        GridView {
            id: gv
            visible: win.grid
            anchors { fill: parent; margins: 4 }
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 112))); cellHeight: 112; clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.grid ? win.shown : []
            C.ScrollBar.vertical: C.ScrollBar { width: 9 }
            delegate: Item {
                id: gd
                required property int index
                required property var modelData
                readonly property bool on: !!win.sel[modelData.path]
                width: gv.cellWidth; height: gv.cellHeight
                Rectangle {
                    anchors.fill: parent; anchors.margins: 3; radius: 9
                    color: gd.on ? Theme.tint(Theme.accent, 0.2) : gh.containsMouse ? Theme.hover : "transparent"
                    border.color: gd.on ? Theme.tint(Theme.accent, 0.5) : "transparent"
                    opacity: win.clip.mode === "cut" && win.clip.paths.includes(gd.modelData.path) ? 0.5 : 1
                    Image { visible: status === Image.Ready; anchors.horizontalCenter: parent.horizontalCenter; y: 8; width: 72; height: 52; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(144, 104); source: gd.modelData.mime.startsWith("image/") && gd.modelData.size < 2e7 ? Sys.fileUrl(gd.modelData.path) : ""; id: thumb }
                    AppIcon { visible: !thumb.visible; anchors.horizontalCenter: parent.horizontalCenter; y: 9; size: 50; name: gd.modelData.icon }
                    Label { x: 5; y: 64; width: parent.width - 10; height: 34; text: gd.modelData.name; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignTop; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    Hit { id: gh; it: gd.modelData; at: gd.index }
                }
            }
        }
        Item {
            visible: !win.grid
            anchors { fill: parent; margins: 4 }
            Row {
                x: 12; height: 30
                Repeater { model: [["Name", "name", 0.46], ["Modified", "modified", 0.22], ["Type", "kind", 0.2], ["Size", "size", 0.1]]
                    Label { required property var modelData; width: (lv.width - 24) * modelData[2]; height: 30; text: modelData[0]; dim: win.sortKey !== modelData[1]; font.pixelSize: 12; font.weight: Font.Medium; MouseArea { anchors.fill: parent; onClicked: win.sortKey = parent.modelData[1] } } }
            }
            ListView {
                id: lv
                y: 30; width: parent.width; height: parent.height - 30; clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: win.grid ? [] : win.shown
                C.ScrollBar.vertical: C.ScrollBar { width: 9 }
                delegate: Rectangle {
                    id: ld
                    required property int index
                    required property var modelData
                    width: lv.width; height: 36; radius: 7
                    color: win.sel[modelData.path] ? Theme.tint(Theme.accent, 0.2) : lh.containsMouse ? Theme.hover : "transparent"
                    Row { x: 12; height: parent.height
                        Item { width: (lv.width - 24) * 0.46; height: 36; AppIcon { size: 22; name: ld.modelData.icon; anchors.verticalCenter: parent.verticalCenter } Label { x: 32; width: parent.width - 40; height: 36; text: ld.modelData.name } }
                        Label { width: (lv.width - 24) * 0.22; height: 36; dim: true; font.pixelSize: 12; text: Qt.formatDateTime(ld.modelData.modified, "d MMM yyyy, hh:mm") }
                        Label { width: (lv.width - 24) * 0.2; height: 36; dim: true; font.pixelSize: 12; text: ld.modelData.kind }
                        Label { width: (lv.width - 24) * 0.1; height: 36; dim: true; font.pixelSize: 12; text: ld.modelData.dir ? "" : Theme.size(ld.modelData.size) } }
                    Hit { id: lh; it: ld.modelData; at: ld.index }
                }
            }
        }
        Column {
            visible: win.shown.length === 0; anchors.centerIn: parent; spacing: 8
            Icon { name: win.query ? "search" : win.trash ? "trash" : "folder"; size: 40; stroke: 1.2; color: Theme.faint; anchors.horizontalCenter: parent.horizontalCenter }
            Label { text: win.query ? "Nothing here matches “" + win.query + "”" : win.trash ? "Trash is empty" : "This folder is empty"; dim: true }
        }
    }
    Item {
        x: 200; width: parent.width - x - 20; y: parent.height - 34; height: 28
        Label { height: 28; dim: true; font.pixelSize: 12; text: win.status || (win.picked.length ? win.picked.length + " selected" + (win.picked.some(i => !i.dir) ? ", " + Theme.size(win.picked.reduce((a, i) => a + (i.dir ? 0 : i.size), 0)) : "") : win.shown.length + (win.shown.length === 1 ? " item" : " items")) }
        Label { id: space; anchors.right: parent.right; height: 28; dim: true; font.pixelSize: 12 }
    }
    Timer { id: wipe; interval: 5000; onTriggered: win.status = "" }
    PopMenu { id: menu }
    Sheet { id: mk; title: "New folder"; ask: true; okText: "Create"; onAccepted: v => v && !v.includes("/") && Sys.run(["mkdir", "--", win.here + "/" + v], (c, o, e) => win.esc("Folder created", c, o, e)) }
    Sheet { id: mkf; title: "New text file"; ask: true; okText: "Create"; onAccepted: v => v && !v.includes("/") && Sys.run(["sh", "-c", 'set -C; : > "$1"', "sh", win.here + "/" + v], (c, o, e) => win.esc("File created", c, o, e)) }
    Sheet { id: rename; title: "Rename"; ask: true; okText: "Rename"; onAccepted: v => v && !v.includes("/") && win.picked.length === 1 && Sys.run(["mv", "-nT", "--", win.picked[0].path, win.here + "/" + v], (c, o, e) => win.esc("Renamed", c, o, e)) }
    Sheet { id: purge; title: "Delete forever?"; body: "You can't get these back."; okText: "Delete"; danger: true; onAccepted: Sys.run(["orion-restore", "--purge", ...win.picked.map(i => i.name)], (c, o, e) => win.esc("Deleted", c, o, e)) }
}
