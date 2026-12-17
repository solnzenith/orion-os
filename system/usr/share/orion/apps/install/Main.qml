import QtQuick
import Orion.Core
import Orion.Ui

// Opens when you double-click an app file: .exe, .msi, .apk, .deb, .rpm, AppImage, Flatpak…
AppWindow {
    id: win
    width: 480; height: 430; minimumWidth: 480; minimumHeight: 380
    appTitle: "App Installer"
    property string file: Sys.args[0] && !Sys.args[0].startsWith("--") ? Sys.localPath(Sys.args[0]) : ""
    readonly property string setupOnly: Sys.args[0] === "--setup" ? Sys.args[1] : ""
    property var info: null
    property string phase: "look"        // look | ready | work | done | error
    property string stage: ""
    property real progress: -1
    property string error: ""
    property var result: []
    property var alt: null
    Component.onCompleted: setupOnly ? begin() : file ? look() : (phase = "error", error = "Open an app file from Files to install it.")

    function look() {
        Sys.run(["/usr/lib/orion/orion-installer", "inspect", file], (c, out) => {
            let r = {}
            try { r = JSON.parse(out.trim().split("\n").pop()) } catch (e) { r = { error: "This file couldn't be read." } }
            if (r.error) { error = r.error; phase = "error"; return }
            info = r; phase = "ready"
            if (r.kind === "windows" || !r.ok) findNative(r.name)
        })
    }
    // Windows apps often have a lighter Linux version. Offer it; never force it.
    function findNative(name) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return
            const hit = (JSON.parse(x.responseText).hits || []).find(h => h.name.toLowerCase() === name.toLowerCase())
            if (hit) alt = hit
        }
        x.open("POST", "https://flathub.org/api/v2/search"); x.setRequestHeader("Content-Type", "application/json"); x.send(JSON.stringify({ query: name }))
    }
    function begin() {
        phase = "work"; stage = "Getting ready"; progress = -1
        const cmd = setupOnly ? ["setup", setupOnly] : ["install", file]
        Sys.stream(["/usr/lib/orion/orion-installer", ...cmd], line => {
            let r; try { r = JSON.parse(line) } catch (e) { return }
            if (r.stage) { stage = r.stage; progress = r.progress === undefined ? -1 : r.progress }
            if (r.error) { error = r.error; phase = "error" }
            if (r.done) { result = r.apps || []; phase = "done"; if (info && info.portable) closer.start() }
        }, code => { if (phase === "work") { error = "It stopped unexpectedly. Try again."; phase = "error" } })
    }
    Timer { id: closer; interval: 1500; onTriggered: win.close() }

    Column {
        anchors { left: parent.left; right: parent.right; margins: 32; verticalCenter: parent.verticalCenter; verticalCenterOffset: -30 }
        spacing: 14
        Item {
            width: 84; height: 84; anchors.horizontalCenter: parent.horizontalCenter
            AppIcon { anchors.fill: parent; size: 84; name: win.phase === "done" && win.result.length && win.info ? "orion-" + (win.info.kind === "android" ? "android" : win.info.kind === "windows" ? "windows" : "install") : win.info && win.info.kind === "windows" ? "orion-windows" : (win.info && win.info.kind === "android") || win.setupOnly === "android" ? "orion-android" : "orion-install" }
            Rectangle { visible: win.phase === "done" || win.phase === "error"; anchors { right: parent.right; bottom: parent.bottom; margins: -4 } width: 30; height: 30; radius: 15; color: win.phase === "done" ? Theme.good : Theme.bad; border.width: 3; border.color: Theme.bg
                Icon { anchors.centerIn: parent; name: win.phase === "done" ? "check" : "close"; size: 14; stroke: 3; color: Theme.bg }
                NumberAnimation on scale { running: win.phase === "done"; from: 0; to: 1; duration: Theme.slow; easing.type: Easing.OutBack } }
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 20; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2
            text: win.phase === "look" ? "Checking the file" : win.phase === "ready" ? (win.info.ok ? win.info.name : "Can't open " + win.info.name) : win.phase === "work" ? (win.setupOnly === "android" ? "Setting up Android" : win.info ? win.info.name : "Working")
                : win.phase === "done" ? (win.result.length ? win.result[0].name + (win.info && win.info.portable ? " is open" : " is ready") : "Finished") : "That didn't work"
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; dim: true; wrapMode: Text.Wrap; lineHeight: 1.25
            visible: text !== ""
            text: win.phase === "ready" ? (win.info.ok ? [win.info.label, win.info.version, Theme.size(win.info.size)].filter(s => s).join("  ·  ") + (win.info.note ? "\n" + win.info.note : "") : win.info.note)
                : win.phase === "work" ? win.stage : win.phase === "done" ? (win.result.length ? "You'll find it in Start." : win.setupOnly ? "You can open Android apps now." : "The installer closed without adding an app to Start.") : win.error
        }
        Meter { visible: win.phase === "work"; width: 260; anchors.horizontalCenter: parent.horizontalCenter; value: win.progress }
        Rectangle {
            visible: win.phase === "ready" && win.info.ok && (win.info.warn !== "" || win.info.setup !== null)
            width: parent.width; height: wl.implicitHeight + 22; radius: 10; color: Theme.hover
            Icon { x: 13; y: 12; name: win.info && win.info.warn ? "alert" : "info"; size: 18; color: win.info && win.info.warn ? Theme.warn : Theme.dim }
            Label { id: wl; x: 42; y: 11; width: parent.width - 56; wrapMode: Text.Wrap; lineHeight: 1.2; text: win.info ? win.info.warn || (win.info.setup === "android" ? "The first Android app also downloads Android itself, about 1 GB." : "The first Windows app takes about a minute longer while support is set up.") : "" }
        }
        Rectangle {
            visible: win.alt !== null && win.phase === "ready"
            width: parent.width; height: 58; radius: 10; color: Theme.hover
            AppIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; size: 34; name: win.alt ? win.alt.icon : "" }
            Column { x: 58; width: parent.width - 150; anchors.verticalCenter: parent.verticalCenter; Label { width: parent.width; text: win.alt ? win.alt.name + " for Linux" : ""; font.weight: Font.Medium } Label { width: parent.width; text: "Uses less memory than the Windows one"; dim: true; font.pixelSize: 12 } }
            Btn { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: "Get it"; onClicked: { Sys.launch(["orion-app", "store", "--app", win.alt.app_id]); win.close() } }
        }
    }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 22 }
        spacing: 8
        Btn { visible: win.phase === "ready" || win.phase === "error"; text: win.phase === "ready" && win.info.ok ? "Cancel" : "Close"; onClicked: win.close() }
        Btn { visible: win.phase === "ready" && win.info.ok; text: win.info ? win.info.action : ""; primary: true; onClicked: win.begin() }
        Btn { visible: win.phase === "error" && (win.info !== null || win.setupOnly !== ""); text: "Try again"; primary: true; onClicked: win.begin() }
        Btn { visible: win.phase === "done"; text: "Close"; onClicked: win.close() }
        Btn { visible: win.phase === "done" && win.result.length > 0; text: "Open"; primary: true; onClicked: { Sys.launch(["gtk-launch", win.result[0].id]); win.close() } }
    }
}
