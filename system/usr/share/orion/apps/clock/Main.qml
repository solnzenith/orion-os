import QtQuick
import QtQuick.Controls.Basic as C
import Orion.Core
import Orion.Ui
AppWindow {
    id: win
    width: 560; height: 520; minimumWidth: 480; appTitle: "Clock"; showTitle: false
    property int tab: 0
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: win.now = new Date() }
    bar: Component { Item { Segments { anchors.centerIn: parent; anchors.horizontalCenterOffset: -34; implicitHeight: 34; options: ["World", "Timer", "Stopwatch"]; index: win.tab; onPicked: i => win.tab = i } } }

    // World clock: offsets come from the system's own time zone data.
    readonly property var cities: Sys.settings.cities || ["Europe/London", "America/New_York", "Asia/Tokyo", "Asia/Kolkata"]
    property var zones: ({})
    function readZones() { Sys.run(["sh", "-c", 'for z in "$@"; do echo "$z $(TZ=$z date +%z)"; done', "sh", ...cities], (c, o) => { const z = {}; for (const l of o.split("\n")) { const m = /^(\S+) ([+-])(\d\d)(\d\d)/.exec(l); if (m) z[m[1]] = (m[2] === "-" ? -1 : 1) * (Number(m[3]) * 60 + Number(m[4])) } zones = z }) }
    onCitiesChanged: readZones()
    Component.onCompleted: readZones()
    function at(z) { const d = new Date(now.getTime() + ((zones[z] || 0) + now.getTimezoneOffset()) * 60000); return d }
    Scroll {
        visible: win.tab === 0; anchors { fill: parent; margins: 12 }
        Column { width: parent.width; spacing: 10
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Theme.clock(win.now); font.pixelSize: 72; font.weight: Font.Light }
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Qt.formatDate(win.now, "dddd, d MMMM yyyy"); dim: true; font.pixelSize: 14; height: 34; verticalAlignment: Text.AlignTop }
            Card { width: parent.width
                Repeater { model: win.cities
                    SettingRow { id: cr; required property string modelData; title: modelData.split("/").pop().replace(/_/g, " "); note: { const h = ((win.zones[modelData] || 0) + win.now.getTimezoneOffset()) / 60; return h === 0 ? "Same time as you" : Math.abs(h) + (Math.abs(h) === 1 ? " hour " : " hours ") + (h > 0 ? "ahead" : "behind") }
                        Row { spacing: 10; Label { height: 30; text: Theme.clock(win.at(cr.modelData)); font.pixelSize: 22 } IconBtn { size: 30; iconSize: 14; icon: "close"; tip: "Remove"; onClicked: Sys.setSetting("cities", win.cities.filter(c => c !== cr.modelData)) } } } } }
            Btn { text: "Add a city"; icon: "plus"; onClicked: { add.open() } } }
    }
    C.Popup {
        id: add
        anchors.centerIn: parent; width: 340; height: 400; modal: true; padding: 12
        property var all: []
        onOpened: { Sys.run(["timedatectl", "list-timezones"], (c, o) => add.all = o.trim().split("\n")); cq.text = ""; cq.forceActiveFocus() }
        background: Rectangle { radius: 14; color: Theme.surface; border.color: Theme.edge }
        Field { id: cq; width: parent.width; icon: "search"; placeholderText: "Search cities" }
        ListView { y: 42; width: parent.width; height: parent.height - 42; clip: true; model: add.all.filter(z => z.toLowerCase().replace(/_/g, " ").includes(cq.text.toLowerCase()) && !win.cities.includes(z))
            delegate: NavItem { required property string modelData; width: ListView.view.width; icon: "globe"; text: modelData.replace(/_/g, " "); onClicked: { Sys.setSetting("cities", win.cities.concat(modelData)); add.close() } } }
    }

    // Timer
    property int len: 300
    property real ends: 0
    property int left: len
    Timer { interval: 200; running: win.ends > 0; repeat: true; onTriggered: { win.left = Math.max(0, Math.ceil((win.ends - Date.now()) / 1000)); if (!win.left) { win.ends = 0; win.left = win.len; Sys.launch(["sh", "-c", "notify-send -u critical -i orion-clock -a Clock \"Time's up\" 'Your timer has finished.'; pw-play /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]) } } }
    function mmss(s) { const h = Math.floor(s / 3600), p = n => String(n).padStart(2, "0"); return (h ? h + ":" : "") + p(Math.floor(s / 60) % 60) + ":" + p(Math.floor(s) % 60) }
    Column {
        visible: win.tab === 1; anchors.centerIn: parent; spacing: 24
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.mmss(win.left); font.pixelSize: 84; font.weight: Font.Light }
        Meter { anchors.horizontalCenter: parent.horizontalCenter; width: 300; value: win.left / win.len }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; Repeater { model: [1, 5, 10, 25, 60]; Btn { required property int modelData; enabled: win.ends === 0; text: modelData + " min"; onClicked: { win.len = modelData * 60; win.left = win.len } } } }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Btn { text: win.ends > 0 ? "Pause" : "Start"; icon: win.ends > 0 ? "pause" : "play"; primary: true; implicitHeight: 40; onClicked: win.ends = win.ends > 0 ? 0 : Date.now() + win.left * 1000 }
            Btn { text: "Reset"; implicitHeight: 40; onClicked: { win.ends = 0; win.left = win.len } } }
    }
    // Stopwatch
    property real began: 0
    property real held: 0
    property real shownMs: 0
    property var laps: []
    Timer { interval: 33; running: win.began > 0 && win.tab === 2; repeat: true; onTriggered: win.shownMs = win.held + Date.now() - win.began }
    Column {
        visible: win.tab === 2; anchors { horizontalCenter: parent.horizontalCenter } y: 60; spacing: 22; width: 320
        Label { anchors.horizontalCenter: parent.horizontalCenter; font.family: Theme.mono; text: win.mmss(win.shownMs / 1000) + "." + String(Math.floor(win.shownMs / 10) % 100).padStart(2, "0"); font.pixelSize: 56; font.weight: Font.Light }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Btn { text: win.began > 0 ? "Stop" : "Start"; icon: win.began > 0 ? "pause" : "play"; primary: true; implicitHeight: 40; onClicked: { if (win.began > 0) { win.held += Date.now() - win.began; win.shownMs = win.held; win.began = 0 } else win.began = Date.now() } }
            Btn { text: win.began > 0 ? "Lap" : "Reset"; implicitHeight: 40; enabled: win.shownMs > 0; onClicked: { if (win.began > 0) win.laps = [win.shownMs].concat(win.laps); else { win.held = 0; win.shownMs = 0; win.laps = [] } } } }
        ListView { width: parent.width; height: 220; clip: true; model: win.laps; delegate: Item { required property int index; required property real modelData; width: 320; height: 32; Label { height: 32; text: "Lap " + (win.laps.length - index); dim: true } Label { anchors.right: parent.right; height: 32; font.family: Theme.mono; text: win.mmss(modelData / 1000) + "." + String(Math.floor(modelData / 10) % 100).padStart(2, "0") } } }
    }
}
