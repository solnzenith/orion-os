import QtQuick
import Quickshell
import Quickshell.Services.Greetd
import Orion.Core
import Orion.Ui
import Orion.Shell

ShellRoot {
    id: root
    property string pending: ""
    readonly property var users: Sys.read("/etc/passwd").split("\n").map(l => l.split(":")).filter(f => Number(f[2]) >= 1000 && Number(f[2]) < 60000).map(f => ({ login: f[0], name: (f[4] || "").split(",")[0] || f[0] }))
    property int which: 0
    SystemClock { id: clock; precision: SystemClock.Minutes }
    FloatingWindow {
        color: "#0e1118"
        implicitWidth: 1366; implicitHeight: 768
        LockView {
            id: view
            anchors.fill: parent
            now: clock.date
            user: root.users.length ? root.users[root.which].name : ""
            busy: root.pending !== ""
            onSubmit: pw => { root.pending = pw || " "; message = ""; Greetd.createSession(root.users[root.which].login) }
            onPower: a => Sys.run(["systemctl", a === "sleep" ? "suspend" : a === "restart" ? "reboot" : "poweroff"])
            Row {
                visible: root.users.length > 1
                anchors { left: parent.left; bottom: parent.bottom; margins: 24 }
                spacing: 8
                Repeater { model: root.users; Btn { required property int index; required property var modelData; text: modelData.name; primary: index === root.which; onClicked: { root.which = index; view.reveal() } } }
            }
        }
    }
    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) { if (responseRequired) Greetd.respond(root.pending) }
        function onAuthFailure(message) { root.pending = ""; view.fail("That password didn't match. Try again.") }
        function onError(error) { root.pending = ""; view.fail("Sign-in failed. Try again.") }
        function onReadyToLaunch() { Greetd.launch(["/usr/bin/orion-session"]) }
    }
}
