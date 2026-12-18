import QtQuick
import Orion.Core
import Orion.Ui
import Orion.Shell
AppWindow {
    id: win
    width: 980; height: 660; minimumWidth: 760; appTitle: "Settings"; showTitle: false
    property string tab: Sys.args[0] || "look"
    readonly property var s: Sys.settings
    readonly property var tabs: [["look", "Appearance", "palette"], ["desktop", "Desktop and dock", "desktop"], ["network", "Network", "wifi"], ["bluetooth", "Bluetooth", "bluetooth"], ["display", "Display", "sun"], ["sound", "Sound", "volume"],
        ["input", "Keyboard and mouse", "keyboard"], ["apps", "Apps", "grid"], ["account", "Account", "user"], ["time", "Date and time", "clock"], ["update", "Updates", "update"], ["about", "About", "info"]]
    readonly property bool droid: Sys.exists("/var/lib/waydroid/waydroid.cfg")
    readonly property bool roomy: { const m = /MemTotal:\s+(\d+)/.exec(Sys.read("/proc/meminfo")); return !!m && Number(m[1]) > 5242880 }
    function set(k, v) { Sys.setSetting(k, v) }
    function wm(k, v) { Sys.setSetting(k, v); Sys.run(["/usr/lib/orion/orion-wm-config"]) }
    function admin(args, done) { Sys.run(["pkexec", "/usr/lib/orion/orion-admin", ...args], done) }
    function opt(k, d) { return s[k] === undefined ? d : s[k] }
    Component.onCompleted: open(tab)
    function open(t) {
        tab = t; page.contentY = 0; msg.text = ""
        if (t === "network") net(); if (t === "bluetooth") bt(false); if (t === "display") disp(); if (t === "sound") snd(); if (t === "apps") lsApps(); if (t === "time") tz(); if (t === "about") about(); if (t === "update" && !["work", "look", "restart"].includes(upd)) lookForUpdates()
    }

    Rectangle {
        x: 8; width: 208; y: -34; height: parent.height + 26; radius: 10; color: Theme.side; z: -1
        Column { x: 6; y: 44; width: parent.width - 12; spacing: 2; Repeater { model: win.tabs; NavItem { required property var modelData; icon: modelData[2]; text: modelData[1]; active: win.tab === modelData[0]; onClicked: win.open(modelData[0]) } } }
    }
    component Head: Label { font.pixelSize: 14; font.weight: Font.DemiBold; height: 36; verticalAlignment: Text.AlignBottom; bottomPadding: 6; leftPadding: 4 }
    component Page: Column { property string tab; visible: win.tab === tab; width: parent ? parent.width : 0; spacing: 6 }
    Scroll {
        id: page
        x: 224; y: -34; width: parent.width - x - 8; height: parent.height + 26
        Column {
            x: 18; width: Math.min(680, parent.width - 40)
            Label { text: (win.tabs.find(t => t[0] === win.tab) || ["", ""])[1]; font.pixelSize: 24; font.weight: Font.Bold; height: 54 }
            Label { id: msg; visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; color: Theme.accentText; bottomPadding: 8 }

            Page { tab: "look"
                Card { width: parent.width; pad: 14
                    Row { spacing: 14
                        Repeater { model: [["Light", false, "dawn.jpg"], ["Dark", true, "belt.jpg"]]
                            Column { id: th; required property var modelData; spacing: 8
                                Rectangle { width: 176; height: 106; radius: 11; color: "transparent"; border.width: Theme.dark === th.modelData[1] ? 3 : 1; border.color: Theme.dark === th.modelData[1] ? Theme.accent : Theme.edge
                                    Image { anchors.fill: parent; anchors.margins: 5; source: Sys.fileUrl("/usr/share/orion/wallpapers/" + th.modelData[2]); sourceSize.width: 340; fillMode: Image.PreserveAspectCrop
                                        Rectangle { x: 34; y: 22; width: 98; height: 56; radius: 6; color: th.modelData[1] ? "#1f2229" : "#ffffff"; Rectangle { x: 8; y: 10; width: 44; height: 5; radius: 2; color: Theme.accent } Rectangle { x: 8; y: 22; width: 74; height: 4; radius: 2; color: th.modelData[1] ? "#4a505c" : "#d4d8de" } Rectangle { x: 8; y: 32; width: 58; height: 4; radius: 2; color: th.modelData[1] ? "#4a505c" : "#d4d8de" } } }
                                    MouseArea { anchors.fill: parent; onClicked: { win.set("dark", th.modelData[1]); win.wm("dark", th.modelData[1]) } } }
                                Label { text: th.modelData[0]; anchors.horizontalCenter: parent.horizontalCenter } } } } }
                Head { text: "Accent colour" }
                Card { width: parent.width; pad: 14
                    Row { spacing: 14
                        Repeater { model: Theme.accents
                            Column { id: ac; required property var modelData; readonly property bool on: Qt.colorEqual(Theme.accent, modelData.color); width: 70; spacing: 6
                                Rectangle { width: 34; height: 34; radius: 17; color: ac.modelData.color; anchors.horizontalCenter: parent.horizontalCenter; scale: ac.on ? 1.12 : 1; Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } } Icon { visible: ac.on; anchors.centerIn: parent; name: "check"; size: 17; stroke: 2.6; color: Theme.accentInk } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.set("accent", ac.modelData.id) } }
                                Label { width: parent.width; text: ac.modelData.name; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; dim: !ac.on } } } } }
                Head { text: "Wallpaper" }
                Card { width: parent.width; pad: 14
                    Flow { width: parent.width; spacing: 10
                        Repeater { model: ["belt", "nebula", "dawn", "slate"].map(n => "/usr/share/orion/wallpapers/" + n + ".jpg").concat(Sys.list(Sys.home + "/Pictures").filter(i => i.mime.startsWith("image/")).slice(0, 8).map(i => i.path))
                            Rectangle { id: wp; required property string modelData; readonly property bool on: win.opt("wallpaper", "") === modelData; width: 144; height: 86; radius: 9; color: Theme.hover; border.width: on ? 3 : 0; border.color: Theme.accent
                                Image { anchors.fill: parent; anchors.margins: wp.on ? 5 : 0; source: Sys.fileUrl(wp.modelData); sourceSize.width: 288; asynchronous: true; fillMode: Image.PreserveAspectCrop }
                                MouseArea { anchors.fill: parent; onClicked: win.set("wallpaper", wp.modelData) } } } }
                    Label { topPadding: 12; text: "Pictures you put in your Pictures folder show up here too."; dim: true; font.pixelSize: 12 } }
                Head { text: "Motion" }
                Card { width: parent.width; SettingRow { icon: "play"; title: "Animations"; note: "Turn these off if this PC feels slow"; Toggle { on: Theme.motion; onToggled: v => { win.set("animations", v); win.wm("animations", v) } } } }
            }
            Page { tab: "desktop"
                Card { width: parent.width
                    SettingRow { icon: "desktop"; title: "Dock icon size"; Slide { width: 190; from: 32; to: 64; value: win.opt("dockSize", 44); onMoved: v => win.set("dockSize", Math.round(v)) } }
                    SettingRow { icon: "zoomin"; title: "Magnify icons under the pointer"; Toggle { on: win.opt("dockMagnify", true); onToggled: v => win.set("dockMagnify", v) } }
                    SettingRow { icon: "down"; title: "Hide the dock until I need it"; note: "Move the pointer to the bottom edge to bring it back"; Toggle { on: win.opt("dockAutohide", false); onToggled: v => win.set("dockAutohide", v) } }
                    SettingRow { icon: "lock"; title: "Lock after"; note: "When nobody is using the PC"; Segments { cell: 66; options: ["5 min", "10 min", "30 min", "Never"]; index: Math.max(0, [5, 10, 30, 0].indexOf(win.opt("lockMinutes", 10))); onPicked: i => { win.wm("lockMinutes", [5, 10, 30, 0][i]); msg.text = "This takes effect the next time you sign in." } } } }
                Head { text: "Shortcuts" }
                Card { width: parent.width
                    Repeater { model: [["Open Start", "Windows key"], ["See all windows", "Windows + Tab"], ["Switch windows", "Alt + Tab"], ["Snap to a side", "Windows + arrow keys"], ["Show the desktop", "Windows + D"], ["Quick settings", "Windows + A"], ["Screenshot", "Windows + Shift + S"], ["Task Manager", "Ctrl + Shift + Esc"], ["Lock", "Windows + L"]]
                        SettingRow { required property var modelData; implicitHeight: 40; title: modelData[0]; Label { height: 24; text: parent.parent.modelData[1]; dim: true } } } }
            }
            Page { tab: "network"
                Card { width: parent.width
                    SettingRow { icon: "wifi"; title: "Wi-Fi"; note: win.ssid ? "Connected to " + win.ssid : "Join a network from the icons at the top right"; Toggle { on: win.wifiOn; onToggled: v => { win.wifiOn = v; Sys.run(["nmcli", "radio", "wifi", v ? "on" : "off"], () => win.net()) } } }
                    SettingRow { icon: "ethernet"; title: "Wired"; note: win.wired ? "Connected" : "Not connected" }
                    SettingRow { visible: win.ip !== ""; icon: "globe"; title: "Address on this network"; Label { text: win.ip; dim: true } } }
                Head { text: "Saved networks"; visible: win.saved.length > 0 }
                Card { width: parent.width; visible: win.saved.length > 0; Repeater { model: win.saved; SettingRow { id: sn; required property string modelData; icon: "wifi"; title: modelData; Btn { text: "Forget"; implicitHeight: 30; onClicked: Sys.run(["nmcli", "connection", "delete", "id", sn.modelData], () => win.net()) } } } }
            }
            Page { tab: "bluetooth"
                Card { width: parent.width; SettingRow { icon: "bluetooth"; title: "Bluetooth"; note: win.btScan ? "Looking for devices" : ""; Toggle { on: win.btOn; onToggled: v => { win.btOn = v; Sys.run(["sh", "-c", v ? "rfkill unblock bluetooth; bluetoothctl power on" : "bluetoothctl power off"], () => win.bt(v)) } } } }
                Head { text: "Devices"; visible: win.btOn }
                Card { width: parent.width; visible: win.btOn && win.btDevs.length > 0
                    Repeater { model: win.btDevs; SettingRow { id: bd; required property var modelData; icon: "bluetooth"; title: modelData.name; note: modelData.on ? "Connected" : modelData.paired ? "Paired" : "New"; Btn { implicitHeight: 30; text: bd.modelData.on ? "Disconnect" : "Connect"; onClicked: { const m = bd.modelData.mac; busy = true; Sys.run(["sh", "-c", bd.modelData.on ? 'bluetoothctl disconnect "$1"' : 'bluetoothctl --timeout 20 pair "$1"; bluetoothctl trust "$1"; bluetoothctl connect "$1"', "sh", m], c => { msg.text = c ? "Couldn't connect. Put the device in pairing mode and try again." : ""; win.bt(false); busy = false }) } } } } }
                Btn { visible: win.btOn; text: "Look for devices"; icon: "search"; busy: win.btScan; onClicked: win.bt(true) }
            }
            Page { tab: "display"
                Repeater { model: win.screens
                    Card { id: sc; required property var modelData; width: parent.width
                        SettingRow { icon: "desktop"; title: sc.modelData.label; note: sc.modelData.mode }
                        SettingRow { title: "Size of text and apps"; Segments { cell: 62; options: ["100%", "125%", "150%", "200%"]; index: Math.max(0, [1, 1.25, 1.5, 2].indexOf(sc.modelData.scale)); onPicked: i => { win.wm("scale", [1, 1.25, 1.5, 2][i]); Sys.run(["wlr-randr", "--output", sc.modelData.name, "--scale", String([1, 1.25, 1.5, 2][i])], () => win.disp()) } } }
                        SettingRow { title: "Resolution"; Row { spacing: 6; Repeater { model: sc.modelData.modes.slice(0, 4); Btn { required property string modelData; implicitHeight: 30; text: modelData; primary: sc.modelData.mode.startsWith(modelData); onClicked: Sys.run(["wlr-randr", "--output", sc.modelData.name, "--mode", modelData], c => { if (c) msg.text = "This screen can't use that resolution."; win.disp() }) } } } } } }
                Label { visible: !win.screens.length; text: "Reading your displays"; dim: true }
            }
            Page { tab: "sound"
                Head { text: "Play sound through" }
                Card { width: parent.width; Repeater { model: win.sinks; SettingRow { required property var modelData; icon: "volume"; title: modelData.name; clickable: true; onClicked: Sys.run(["wpctl", "set-default", modelData.id], () => win.snd()); Icon { name: "check"; visible: modelData.def; color: Theme.accentText } } }
                    SettingRow { visible: !win.sinks.length; title: "No speakers or headphones found" } }
                Head { text: "Record sound from" }
                Card { width: parent.width; Repeater { model: win.sources; SettingRow { required property var modelData; icon: "music"; title: modelData.name; clickable: true; onClicked: Sys.run(["wpctl", "set-default", modelData.id], () => win.snd()); Icon { name: "check"; visible: modelData.def; color: Theme.accentText } } }
                    SettingRow { visible: win.sources.length > 0; icon: "volume"; title: "Microphone level"; note: "Raise it if people can't hear you well"; Slide { width: 190; from: 0; to: 1.5; value: win.micLevel; onMoved: v => { win.micLevel = v; mic.restart() } Timer { id: mic; interval: 150; onTriggered: Sys.run(["sh", "-c", 'wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0; wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "$1"', "sh", win.micLevel.toFixed(2)]) } } }
                    SettingRow { visible: win.sources.length > 0; icon: "play"; title: "Test the microphone"; note: win.micTest || "Records for four seconds, then plays it back"; Btn { text: "Test"; implicitHeight: 30; busy: win.micTest !== ""; onClicked: { win.micTest = "Speak now"; heard.start(); Sys.run(["sh", "-c", 'f=$(mktemp -p "$XDG_RUNTIME_DIR" mic.XXXX.wav); timeout 4 pw-record "$f"; pw-play "$f"; rm -f "$f"'], () => { win.micTest = ""; heard.stop() }) } Timer { id: heard; interval: 4000; onTriggered: win.micTest = "Playing it back" } } }
                    SettingRow { visible: !win.sources.length; title: "No microphone found" } }
            }
            Page { tab: "input"
                Card { width: parent.width
                    SettingRow { icon: "mouse"; title: "Mouse speed"; Slide { width: 190; from: -1; to: 1; value: win.opt("pointerSpeed", 0.4); onMoved: v => spd.go("pointerSpeed", v) } }
                    SettingRow { icon: "mouse"; title: "Touchpad speed"; Slide { width: 190; from: -1; to: 1; value: win.opt("touchpadSpeed", 0.3); onMoved: v => spd.go("touchpadSpeed", v) } }
                    SettingRow { icon: "down"; title: "Wheel speed"; Slide { width: 190; from: 0.3; to: 3; value: win.opt("wheelSpeed", 1); onMoved: v => spd.go("wheelSpeed", v) } }
                    SettingRow { icon: "mouse"; title: "Enhance pointer precision"; note: "Quick movements go further, as on Windows. Turn it off for games"; Toggle { on: win.opt("pointerAccel", true); onToggled: v => win.wm("pointerAccel", v) } }
                    SettingRow { icon: "mouse"; title: "Swap left and right buttons"; Toggle { on: win.opt("leftHanded", false); onToggled: v => win.wm("leftHanded", v) } }
                    SettingRow { icon: "keyboard"; title: "Tap the touchpad to click"; Toggle { on: win.opt("tapToClick", true); onToggled: v => win.wm("tapToClick", v) } }
                    SettingRow { icon: "down"; title: "Natural scrolling on the touchpad"; note: "The page follows your fingers"; Toggle { on: win.opt("naturalScroll", true); onToggled: v => win.wm("naturalScroll", v) } } }
                Head { text: "Keyboard layout" }
                Card { width: parent.width; Repeater { model: [["us", "English (US)"], ["gb", "English (UK)"], ["in", "Indian"], ["de", "German"], ["fr", "French"], ["es", "Spanish"], ["it", "Italian"], ["pt", "Portuguese"], ["br", "Portuguese (Brazil)"], ["ru", "Russian"], ["ara", "Arabic"], ["jp", "Japanese"], ["tr", "Turkish"], ["pl", "Polish"]]
                    SettingRow { required property var modelData; implicitHeight: 42; title: modelData[1]; clickable: true; onClicked: win.wm("kbLayout", modelData[0]); Icon { name: "check"; visible: win.opt("kbLayout", "us") === modelData[0]; color: Theme.accentText } } } }
            }
            Page { tab: "apps"
                Card { width: parent.width
                    SettingRow { icon: "window"; title: "Windows apps"; note: "Open any .exe or .msi, or pick one in the Store"; Btn { text: "Open the Store"; onClicked: Sys.launch(["orion-app", "store"]) } }
                    SettingRow { icon: "leaf"; title: "Keep Windows apps running after I close them"; note: "Messages still arrive, but closed apps go on using memory"; Toggle { on: win.opt("keepWindows", false); onToggled: v => win.set("keepWindows", v) } }
                    SettingRow { icon: "sun"; title: "Use the graphics chip"; note: "Faster and cooler. Takes effect the next time an app opens"; Toggle { on: win.opt("windowsGpu", true); onToggled: v => { win.set("windowsGpu", v); if (v) Sys.run(["/usr/lib/orion/orion-installer", "plain", "--none"], () => win.lsApps()) } } }
                    SettingRow { visible: win.droid; icon: "phone"; title: "Android apps"; Btn { text: "Open Android"; onClicked: Sys.launch(["/usr/lib/orion/orion-android"]) } }
                    SettingRow { visible: win.droid; icon: "leaf"; title: "Keep Android ready"; note: "Android apps open faster, but it uses about 700 MB of memory"; Toggle { on: win.opt("androidReady", win.roomy); onToggled: v => win.set("androidReady", v) } } }
                Head { text: "Installed" }
                Label { visible: !win.mine.length; text: "Apps you install will be listed here."; dim: true }
                Card { width: parent.width; visible: win.mine.length > 0; Repeater { model: win.mine
                    SettingRow { id: ar; required property var modelData; image: modelData.icon || "orion-install"; title: modelData.name; note: ({ windows: "Windows app", android: "Android app", java: "Java app" })[modelData.kind] || "App"
                        color: Sys.args[1] === modelData.id ? Theme.tint(Theme.accent, 0.12) : "transparent"
                        Row { spacing: 6
                            Btn { visible: ar.modelData.kind === "windows" && win.opt("windowsGpu", true); text: ar.modelData.plain ? "Use graphics chip" : "Window looks wrong?"; implicitHeight: 30; onClicked: Sys.run(["/usr/lib/orion/orion-installer", "plain", ar.modelData.id], () => { msg.text = ar.modelData.name + (ar.modelData.plain ? " will use the graphics chip" : " will be drawn in a safer, slower way") + " the next time it opens."; page.contentY = 0; win.lsApps() }) }
                            Btn { text: "Remove"; danger: true; implicitHeight: 30; busy: win.removing === ar.modelData.id; onClicked: { rm.target = ar.modelData; rm.open() } } } } } }
            }
            Page { tab: "account"
                Card { width: parent.width
                    SettingRow { icon: "user"; title: Sys.user; note: "Administrator" }
                    SettingRow { icon: "lock"; title: "Password"; note: "Changes the password you sign in with"; Btn { text: "Change"; onClicked: Sys.launch(["foot", "-T", "Change password", "sh", "-c", "passwd; echo; echo 'You can close this window.'; read _"]) } }
                    SettingRow { icon: "logout"; title: "Sign out"; Btn { text: "Sign out"; onClicked: Sys.run(["/usr/lib/orion/orion-ipc", "power"]) } } }
            }
            Page { tab: "time"
                Card { width: parent.width
                    SettingRow { icon: "clock"; title: "24-hour clock"; Toggle { on: win.opt("clock24", false); onToggled: v => win.set("clock24", v) } }
                    SettingRow { icon: "globe"; title: "Time zone"; note: win.zone; Btn { text: "Change"; onClicked: { zn.value = win.zone; zn.open() } } } }
            }
            Page { tab: "update"
                Card { width: parent.width; pad: 18; Column { width: parent.width; spacing: 12
                    Label { text: win.updTitle; font.pixelSize: 17; font.weight: Font.DemiBold }
                    Label { width: parent.width; text: win.updText; dim: win.upd !== "fail"; color: win.upd === "fail" ? Theme.bad : Theme.dim; wrapMode: Text.Wrap; lineHeight: 1.3; maximumLineCount: 5 }
                    Meter { visible: win.upd === "work" || win.upd === "look"; width: parent.width; value: win.updAt }
                    Row { visible: win.upd !== "work" && win.upd !== "look"; spacing: 8
                        Btn { visible: win.upd === "restart"; text: "Restart now"; primary: true; icon: "restart"; onClicked: Sys.run(["systemctl", "reboot"]) }
                        Btn { visible: win.upd !== "restart" && !win.upds.live; text: win.upd === "fail" ? "Try again" : "Update now"; primary: win.updCount > 0 || win.upd === "fail"; icon: "update"; onClicked: win.update() }
                        Btn { visible: win.upd !== "restart"; text: "Check again"; onClicked: win.lookForUpdates() } } } }
                Card { width: parent.width
                    SettingRow { icon: "info"; title: "Orion version"; note: win.upds.orion && win.upds.orion.new ? "Version " + win.upds.orion.new + " is ready" + (win.upds.orion.notes ? ": " + win.upds.orion.notes : "") : ""; Label { text: win.upds.orion ? win.upds.orion.have : ""; dim: true } }
                    SettingRow { icon: "lock"; title: "Your files are safe"; note: "Updates replace Orion's own files only. Your files, apps and settings stay where they are, and you don't need a USB drive." }
                    SettingRow { visible: !!win.upds.back && win.upd !== "work"; icon: "undo"; title: "Something wrong after an update?"; note: "Puts back the Orion you had before. System software stays updated."; Btn { text: "Go back"; onClicked: gb.open() } } }
            }
            Page { tab: "about"
                Card { width: parent.width; pad: 22; Row { spacing: 22; Logo { size: 72 } Column { spacing: 4; anchors.verticalCenter: parent.verticalCenter; Label { text: "Orion OS"; font.pixelSize: 24; font.weight: Font.Bold } Label { text: win.facts.version || ""; dim: true } } } }
                Card { width: parent.width
                    Repeater { model: [["Name", win.facts.host], ["Processor", win.facts.cpu], ["Memory", win.facts.mem], ["Graphics", win.facts.gpu], ["Storage", win.facts.disk], ["Kernel", win.facts.kernel], ["On for", win.facts.up]].filter(r => r[1])
                        SettingRow { id: fr; required property var modelData; implicitHeight: 44; title: modelData[0]; Label { width: Math.min(implicitWidth, 420); text: fr.modelData[1]; dim: true } } } }
                Label { width: parent.width; topPadding: 8; dim: true; font.pixelSize: 12; wrapMode: Text.Wrap; text: "Built on Debian, Wayfire, Quickshell, Wine, Waydroid and Flatpak. Orion is not affiliated with any of them." }
            }
            Item { width: 1; height: 30 }
        }
    }
    property bool busy: false

    property bool wifiOn: true
    property bool wired: false
    property string ssid: ""
    property string ip: ""
    property var saved: []
    function net() {
        Sys.run(["nmcli", "radio", "wifi"], (c, o) => wifiOn = o.trim() === "enabled")
        Sys.run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"], (c, o) => { wired = /^ethernet:connected/m.test(o); const m = /^wifi:connected:(.+)$/m.exec(o); ssid = m ? m[1].replace(/\\:/g, ":") : "" })
        Sys.run(["nmcli", "-t", "-f", "TYPE,NAME", "connection", "show"], (c, o) => saved = o.split("\n").filter(l => l.startsWith("802-11-wireless:")).map(l => l.slice(16).replace(/\\:/g, ":")))
        Sys.run(["hostname", "-I"], (c, o) => ip = o.trim().split(" ")[0] || "")
    }
    property bool btOn: false
    property bool btScan: false
    property var btDevs: []
    function bt(scan) {
        Sys.run(["sh", "-c", "bluetoothctl show | grep -q 'Powered: yes'"], c => btOn = c === 0)
        const read = () => Sys.run(["sh", "-c", "bluetoothctl devices | while read -r _ mac name; do i=$(bluetoothctl info $mac); echo \"$mac|$(echo \"$i\" | grep -c 'Connected: yes')|$(echo \"$i\" | grep -c 'Paired: yes')|$name\"; done"], (c, o) => { btDevs = o.split("\n").map(l => l.split("|")).filter(f => f.length > 3 && !/^([0-9A-F]{2}-){5}/.test(f[3])).map(f => ({ mac: f[0], on: f[1] === "1", paired: f[2] === "1", name: f.slice(3).join("|") })).sort((a, b) => b.on - a.on || b.paired - a.paired); btScan = false })
        if (scan) { btScan = true; Sys.run(["bluetoothctl", "--timeout", "8", "scan", "on"], read) } else read()
    }
    property var screens: []
    function disp() { Sys.run(["wlr-randr", "--json"], (c, o) => { try { screens = JSON.parse(o).filter(d => d.enabled).map(d => { const cur = d.modes.find(m => m.current) || {}; const seen = {}; return { name: d.name, label: [d.make, d.model].filter(x => x && x !== "Unknown").join(" ") || d.name, scale: d.scale, mode: cur.width + "x" + cur.height + " at " + Math.round(cur.refresh) + " Hz", modes: d.modes.map(m => m.width + "x" + m.height).filter(m => !seen[m] && (seen[m] = true)) } }) } catch (e) { screens = [] } }) }
    property var sinks: []
    property var sources: []
    property real micLevel: 1
    property string micTest: ""
    function snd() {
        Sys.run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"], (c, o) => { const m = /([\d.]+)/.exec(o); if (c === 0 && m) micLevel = Number(m[1]) })
        Sys.run(["sh", "-c", "pactl get-default-sink; pactl get-default-source; pactl -f json list sinks; echo; echo ====; pactl -f json list sources"], (c, o) => {
            try {
                const l = o.split("\n"), def = [l[0], l[1]], j = l.slice(2).join("\n").split("====")
                const map = (t, d) => JSON.parse(t).filter(x => !x.name.endsWith(".monitor")).map(x => ({ id: String(x.properties["object.id"]), name: x.description, def: x.name === d }))
                sinks = map(j[0], def[0]); sources = map(j[1], def[1])
            } catch (e) { sinks = []; sources = [] }
        })
    }
    Timer { id: spd; property string key; property real v; interval: 250; function go(k, x) { key = k; v = x; restart() } onTriggered: win.wm(key, Math.round(v * 20) / 20) }
    property var mine: []
    property string removing: ""
    function lsApps() { Sys.run(["/usr/lib/orion/orion-installer", "apps"], (c, o) => { try { mine = JSON.parse(o).apps } catch (e) { mine = [] } }) }
    Sheet { id: rm; property var target: null; title: "Remove " + (target ? target.name : "") + "?"; body: "Its settings may stay in your home folder."; okText: "Remove"; danger: true; onAccepted: { win.removing = target.id; Sys.run(["/usr/lib/orion/orion-installer", "remove", target.id], (c, o) => { win.removing = ""; if (c) try { msg.text = JSON.parse(o.trim().split("\n").pop()).error } catch (e) {} win.lsApps() }) } }
    property string zone: ""
    function tz() { Sys.run(["timedatectl", "show", "-p", "Timezone", "--value"], (c, o) => zone = o.trim()) }
    Sheet { id: zn; title: "Time zone"; body: "For example Asia/Kolkata or Europe/London."; ask: true; okText: "Set"; onAccepted: v => win.admin(["timezone", v], c => { msg.text = c ? "That time zone isn't known. Check the spelling." : ""; win.tz() }) }
    property string upd: ""                 // "", look, work, done, restart, fail
    property string updLine: ""
    property real updAt: -1
    property var upds: ({})
    readonly property int updCount: (upds.orion && upds.orion.new ? 1 : 0) + (upds.packages || 0) + (upds.apps || 0)
    readonly property string updTitle: ({ look: "Checking for updates", work: "Updating", restart: "Restart to finish", fail: "The update didn't finish", done: "You're up to date" })[upd]
        || (upds.live ? "Install Orion to get updates" : upds.orion && upds.orion.new ? "A new version of Orion is ready" : updCount ? "Updates are ready" : upds.orion && upds.orion.online ? "You're up to date" : "Couldn't check for updates")
    readonly property string updText: upd === "look" ? "This takes a few seconds." : upd === "work" || upd === "fail" ? updLine : upd === "restart" ? "The update is installed. It takes effect when you restart." : upd === "done" ? updLine
        : upds.live ? "You're running Orion from the USB drive, where nothing is kept. Once it's installed, updates arrive here." : updCount ? [upds.orion && upds.orion.new ? "Orion " + upds.orion.new : "", upds.packages ? upds.packages + (upds.packages === 1 ? " system package" : " system packages") : "", upds.apps ? upds.apps + (upds.apps === 1 ? " app" : " apps") : ""].filter(s => s).join(", ") + ". You can keep working while they install."
        : upds.orion && upds.orion.online ? "Security fixes also install by themselves once a day." : "Check your internet connection, then try again."
    function lookForUpdates() {
        upd = "look"; updAt = -1
        Sys.run(["/usr/lib/orion/orion-update", "check"], (c, o) => { try { upds = JSON.parse(o) } catch (e) { upds = ({}) } upd = "" })
    }
    function updRead(l) {
        let m
        if (l.startsWith("@step ")) { updLine = l.slice(6); updAt = -1 }
        else if (l === "@restart") updRestart = true
        else if ((m = /^(dl|pm)status:[^:]*:([\d.]+):/.exec(l))) updAt = Number(m[2]) / 100
        else if (l.startsWith("E:")) updError = l.slice(2).trim()
    }
    property bool updRestart: false
    property string updError: ""
    function runUpdate(verb, next) {
        upd = "work"; updAt = -1; updLine = "Waiting for your permission"; updRestart = false; updError = ""
        Sys.stream(["sh", "-c", 'exec pkexec /usr/lib/orion/orion-admin "$1" 2>&1', "sh", verb], updRead, c => {
            if (c === 126 || c === 127) { upd = ""; return }
            if (c) { updLine = updError || "Something went wrong. Nothing was lost; try again."; upd = "fail"; return }
            next()
        })
    }
    function update() {
        runUpdate("update", () => {
            updLine = "Updating apps"; updAt = -1
            Sys.stream(["sh", "-c", "! command -v flatpak >/dev/null || exec flatpak update --user -y --noninteractive"], l => {}, c => {
                updLine = c ? "Orion is current, but some Store apps couldn't be updated." : "Everything is current as of " + Theme.clock(new Date()) + "."
                upd = updRestart ? "restart" : "done"
                Sys.run(["/usr/lib/orion/orion-update", "check"], (c2, o) => { try { upds = JSON.parse(o) } catch (e) {} })
            })
        })
    }
    Sheet { id: gb; title: "Go back to the earlier Orion?"; body: "Your files and apps stay as they are. You'll need to restart afterwards."; okText: "Go back"; onAccepted: win.runUpdate("orion-back", () => { win.upd = "restart" }) }
    property var facts: ({})
    function about() {
        Sys.run(["sh", "-c", ". /etc/os-release; echo \"version=$NAME $(cat /usr/share/orion/version)\"; echo \"host=$(hostname)\"; echo \"cpu=$(sed -n 's/^model name.*: //p' /proc/cpuinfo | head -1)\"; echo \"mem=$(awk '/MemTotal/{printf \"%.1f GB\", $2/1048576}' /proc/meminfo)\"; echo \"gpu=$(lspci 2>/dev/null | sed -n 's/.*\\(VGA\\|3D\\|Display\\)[^:]*: //p' | head -1)\"; echo \"disk=$(df -h --output=avail,size / | awk 'NR==2{print $1\" free of \"$2}')\"; echo \"kernel=$(uname -r)\"; echo \"up=$(uptime -p | sed 's/^up //')\""], (c, o) => { const f = {}; for (const l of o.split("\n")) { const i = l.indexOf("="); if (i > 0) f[l.slice(0, i)] = l.slice(i + 1) } facts = f })
    }
}
