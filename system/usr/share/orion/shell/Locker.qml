import QtQuick
import Quickshell.Wayland
import Quickshell.Services.Pam
import Orion.Shell

WlSessionLock {
    id: root
    property date now
    property string user
    property bool live: false
    property string pending: ""
    property string error: ""
    signal power(string action)
    signal failed(string text)
    property PamContext pam: PamContext {
        config: "orion-lock"
        onPamMessage: if (responseRequired) respond(root.pending)   // every question gets an answer, on every try
        onCompleted: r => {
            root.pending = ""
            if (r === PamResult.Success) root.locked = false
            else root.failed("That password didn't match. Try again.")
        }
    }
    surface: Component {
        WlSessionLockSurface {
            color: "#0e1118"
            LockView {
                id: view
                anchors.fill: parent
                now: root.now; user: root.user; busy: root.pam.active
                message: root.live ? "The password for this trial session is: live" : ""
                onSubmit: pw => { if (root.pam.active) return; root.pending = pw; root.pam.start() }
                onPower: a => root.power(a)
                Connections { target: root; function onFailed(t) { view.fail(t) } }
            }
        }
    }
}
