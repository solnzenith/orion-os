import QtQuick
import Orion.Core
import Orion.Ui
Panel {
    id: root
    property var st
    property string page: ""
    property string joining: ""
    width: 348
    height: (page === "" ? main.implicitHeight : 420) + 32
    Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
    function reset() { page = ""; joining = "" }

    component Quick: Rectangle {
        id: q
        property string icon
        property string title
        property string note
        property bool on: false
        property bool more: false
        signal clicked()
        signal expand()
        width: (main.width - 10) / 2; height: 58; radius: 13
        color: on ? Theme.tint(Theme.accent, Theme.dark ? 0.2 : 0.26) : Theme.hover
        Behavior on color { ColorAnimation { duration: Theme.normal } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: e => q.more && e.x > 50 ? q.expand() : q.clicked() }   // the round icon switches it, the rest opens the list
        Rectangle {
            x: 11; width: 34; height: 34; radius: 17; anchors.verticalCenter: parent.verticalCenter
            color: q.on ? Theme.accent : Theme.press
            Behavior on color { ColorAnimation { duration: Theme.normal } }
            Icon { anchors.centerIn: parent; name: q.icon; size: 17; color: q.on ? Theme.accentInk : Theme.text }
        }
        Column {
            x: 54; width: parent.width - x - (q.more ? 30 : 8); anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Label { width: parent.width; text: q.title; font.weight: Font.Medium }
            Label { width: parent.width; text: q.note; dim: true; font.pixelSize: 11 }
        }
        IconBtn { visible: q.more; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; size: 26; iconSize: 14; icon: "right"; onClicked: q.expand() }
    }

    Column {
        id: main
        x: 16; y: 16; width: parent.width - 32; spacing: 10
        visible: root.page === ""
        Grid {
            columns: 2; spacing: 10
            Quick { icon: st.wired ? "ethernet" : "wifi"; title: st.wired ? "Wired" : "Wi-Fi"; note: st.wired ? "Connected" : !st.wifiOn ? "Off" : st.ssid || "No network"; on: st.wired || st.wifiOn; more: st.wifiOn; onClicked: st.setWifi(!st.wifiOn); onExpand: { st.scanWifi(); root.page = "wifi" } }
            Quick { icon: "bluetooth"; title: "Bluetooth"; note: !st.hasBt ? "Not available" : st.btOn ? "On" : "Off"; on: st.btOn; enabled: st.hasBt; opacity: enabled ? 1 : 0.5; more: st.btOn; onClicked: st.setBluetooth(!st.btOn); onExpand: { st.panel = ""; Sys.launch(["orion-app", "settings", "bluetooth"]) } }
            Quick { icon: "moon"; title: "Dark mode"; note: Theme.dark ? "On" : "Off"; on: Theme.dark; onClicked: Sys.setSetting("dark", !Theme.dark) }
            Quick { icon: "night"; title: "Night light"; note: st.nightOn ? "Warmer colours" : "Off"; on: st.nightOn; onClicked: st.setNight(!st.nightOn) }
            Quick { icon: st.dnd ? "belloff" : "bell"; title: "Do not disturb"; note: st.dnd ? "On" : "Off"; on: st.dnd; onClicked: Sys.setSetting("dnd", !st.dnd) }
            Quick { icon: "leaf"; title: "Power saver"; note: st.powerMode === "power-saver" ? "On" : "Off"; on: st.powerMode === "power-saver"; onClicked: st.setPowerMode(on ? "balanced" : "power-saver") }
        }
        Rectangle {
            width: parent.width; radius: 13; color: Theme.hover; height: sl.implicitHeight + 20
            Column {
                id: sl
                x: 12; y: 10; width: parent.width - 24; spacing: 6
                Row { spacing: 8; IconBtn { size: 28; icon: st.volIcon; tip: st.muted ? "Unmute" : "Mute"; onClicked: st.setMuted(!st.muted) } Slide { width: sl.width - 36; anchors.verticalCenter: parent.verticalCenter; value: st.muted ? 0 : st.volume; onMoved: v => st.setVolume(v) } }
                Row { visible: st.hasBacklight; spacing: 8; IconBtn { size: 28; icon: "sun"; tip: "Brightness" } Slide { width: sl.width - 36; anchors.verticalCenter: parent.verticalCenter; from: 0.05; value: st.brightness; onMoved: v => st.setBrightness(v) } }
            }
        }
        Rectangle {
            visible: st.media !== null
            width: parent.width; height: 58; radius: 13; color: Theme.hover
            Column { x: 14; width: parent.width - 126; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Label { width: parent.width; text: st.media ? st.media.title : ""; font.weight: Font.Medium }
                Label { width: parent.width; text: st.media ? st.media.artist : ""; dim: true; font.pixelSize: 12 } }
            Row { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                IconBtn { icon: "prev"; tip: "Previous"; onClicked: st.mediaKey("prev") }
                IconBtn { icon: st.media && st.media.playing ? "pause" : "play"; tip: "Play or pause"; onClicked: st.mediaKey("toggle") }
                IconBtn { icon: "next"; tip: "Next"; onClicked: st.mediaKey("next") } }
        }
        Item {
            width: parent.width; height: 32
            Label { anchors.verticalCenter: parent.verticalCenter; x: 4; dim: true; text: st.hasBattery ? Math.round(st.battery * 100) + "%" + (st.charging ? ", charging" : " battery") : "Plugged in" }
            Row { anchors.right: parent.right; spacing: 2
                IconBtn { icon: "crop"; tip: "Screenshot"; onClicked: { st.panel = ""; Sys.launch(["orion-snip"]) } }
                IconBtn { icon: "lock"; tip: "Lock"; onClicked: st.session("lock") }
                IconBtn { icon: "gear"; tip: "Settings"; onClicked: { st.panel = ""; Sys.launch(["orion-app", "settings"]) } }
                IconBtn { icon: "power"; tip: "Power"; onClicked: st.panel = "power" } }
        }
    }

    Item {
        visible: root.page === "wifi"
        x: 16; y: 16; width: parent.width - 32; height: 420
        Row { spacing: 6
            IconBtn { icon: "left"; tip: "Back"; onClicked: root.reset() }
            Label { height: 32; text: "Wi-Fi"; font.pixelSize: 15; font.weight: Font.DemiBold } }
        IconBtn { anchors.right: parent.right; icon: "update"; tip: "Scan again"; onClicked: st.scanWifi() }
        ListView {
            y: 42; width: parent.width; height: parent.height - 46; clip: true
            // Networks come and go while scanning. Hold still while a password is being typed, or it would be lost.
            property var shown: []
            Component.onCompleted: shown = st.networks
            readonly property bool typing: root.joining !== ""
            onTypingChanged: if (!typing) shown = st.networks
            Connections { target: st; function onNetworksChanged() { if (!root.joining) list.shown = st.networks } }
            id: list; model: shown
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: net
                required property var modelData
                readonly property bool open: root.joining === modelData.ssid
                width: ListView.view.width; height: open ? 92 : 44; radius: 10
                color: open || nm.containsMouse ? Theme.hover : "transparent"
                Behavior on height { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                MouseArea { id: nm; width: parent.width; height: 44; hoverEnabled: true
                    onClicked: modelData.active ? null : modelData.secure && !modelData.known ? (root.joining = net.open ? "" : modelData.ssid) : st.joinWifi(modelData.ssid, "") }
                Icon { x: 12; y: 13; name: "wifi"; size: 18; opacity: 0.35 + modelData.strength / 155 }
                Label { x: 42; width: parent.width - 130; height: 44; text: modelData.ssid; font.weight: modelData.active ? Font.DemiBold : Font.Normal }
                Label { visible: !!modelData.active; anchors.right: parent.right; anchors.rightMargin: 12; height: 44; text: "Connected"; color: Theme.accentText; font.pixelSize: 12 }
                Icon { visible: modelData.secure && !modelData.active; anchors.right: parent.right; anchors.rightMargin: 14; y: 15; name: "lock"; size: 14; color: Theme.dim }
                Field { id: pw; visible: net.open; x: 10; y: 46; width: parent.width - 98; echoMode: TextInput.Password; placeholderText: st.wifiError || "Password"; onVisibleChanged: if (visible) forceActiveFocus(); onAccepted: st.joinWifi(modelData.ssid, text)
                    Connections { target: st; function onWifiErrorChanged() { if (st.wifiError && net.open) { pw.text = ""; pw.forceActiveFocus() } } } }
                Btn { visible: net.open; anchors.right: parent.right; anchors.rightMargin: 10; y: 46; text: "Join"; primary: true; busy: st.wifiBusy; onClicked: st.joinWifi(modelData.ssid, pw.text) }
            }
        }
        Label { visible: !st.networks.length; anchors.centerIn: parent; text: "Looking for networks…"; dim: true }
    }
}
