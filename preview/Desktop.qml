import QtQuick
import Orion.Core
import Orion.Ui
import Orion.Shell
// The shell on a fake screen, for design work without Linux.
Window {
    id: w
    width: 1366; height: 768; visible: true; flags: Qt.FramelessWindowHint
    property alias st: st
    property alias start: start
    property alias dock: dock
    property alias lock: lock
    property alias osd: osd
    ShellState {
        id: st
        now: new Date(2026, 11, 17, 21, 41)
        ssid: "Skylark"; strength: 80; hasBattery: true; battery: 0.72; volume: 0.6; hasBacklight: true; brightness: 0.8
        activeTitle: "Files"
        userName: "Sam"
        networks: [{ ssid: "Skylark", strength: 90, secure: true, active: true }, { ssid: "Linden 5G", strength: 60, secure: true }, { ssid: "Cafe Guest", strength: 35, secure: false }]
        apps: [["orion-files", "Files"], ["firefox-esr", "Firefox"], ["orion-store", "Store"], ["orion-settings", "Settings"], ["orion-terminal", "Terminal"], ["orion-notes", "Notes"], ["orion-calculator", "Calculator"], ["orion-photos", "Photos"], ["orion-media", "Media Player"], ["orion-monitor", "Task Manager"], ["orion-paint", "Paint"], ["orion-clock", "Clock"], ["orion-snip", "Screenshot"], ["orion-camera", "Camera"], ["orion-android", "Android"], ["orion-windows", "Windows Apps"]]
            .map(a => ({ id: a[0], name: a[1], generic: "", icon: a[0], keywords: "", categories: "", letter: a[1][0] })).sort((a, b) => a.name.localeCompare(b.name))
        windows: [{ id: "orion-files", title: "Files", active: true }, { id: "firefox-esr", title: "Firefox", active: false }]
        recent: [{ name: "Trip budget.xlsx", path: "/a", icon: "x-office-spreadsheet", when: "Yesterday at 18:20" }, { name: "Observatory.png", path: "/b", icon: "image-x-generic", when: "Monday at 11:02" }, { name: "Cover letter.docx", path: "/c", icon: "x-office-document", when: "12 Dec" }]
        notes: [{ id: 1, icon: "orion-store", title: "3 updates installed", body: "Firefox, GIMP and VLC are up to date.", actions: [] }]
    }
    Wallpaper { anchors.fill: parent }
    TopBar { width: parent.width; st: st }
    Dock { id: dock; width: parent.width; anchors.bottom: parent.bottom; st: st }
    StartMenu { id: start; st: st; visible: st.panel === "start"; anchors.horizontalCenter: parent.horizontalCenter; y: w.height - height - 82 }
    ControlCenter { st: st; visible: st.panel === "control"; x: w.width - width - 10; y: 40 }
    CalendarPanel { st: st; visible: st.panel === "calendar"; x: w.width - width - 10; y: 40 }
    SystemMenu { st: st; visible: st.panel === "system"; x: 8; y: 38 }
    PowerView { st: st; visible: st.panel === "power"; anchors.fill: parent }
    Osd { id: osd; anchors.horizontalCenter: parent.horizontalCenter; y: w.height - 150 }
    LockView { id: lock; anchors.fill: parent; visible: false; user: "Sam"; now: st.now }
}
