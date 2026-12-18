import QtQuick
import QtQuick.Controls.Basic as C
C.TextField {
    id: root
    property string icon: ""
    property bool secret: false      // hides what is typed, with a button to look at it
    property bool peek: false
    echoMode: secret && !peek ? TextInput.Password : TextInput.Normal
    inputMethodHints: secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase : Qt.ImhNone
    onTextChanged: if (!text) peek = false      // the next one starts hidden again
    onVisibleChanged: if (!visible) peek = false
    implicitHeight: 34
    leftPadding: icon ? 34 : 12
    rightPadding: secret ? 40 : 12
    color: Theme.text
    placeholderTextColor: Theme.faint
    font.family: Theme.font
    font.pixelSize: 13
    selectionColor: Theme.tint(Theme.accent, 0.45)
    selectedTextColor: Theme.text
    selectByMouse: true
    verticalAlignment: TextInput.AlignVCenter
    background: Rectangle {
        radius: Theme.small
        color: Theme.field
        border.width: root.activeFocus ? 2 : 1
        border.color: root.activeFocus ? Theme.accent : Theme.edge
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }
    IconBtn { visible: root.secret && root.text !== ""; size: 28; iconSize: 16; anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } icon: root.peek ? "eyeoff" : "eye"; tip: root.peek ? "Hide password" : "Show password"; ink: Theme.dim; onClicked: { root.peek = !root.peek; root.forceActiveFocus() } }
    Icon { visible: root.icon !== ""; name: root.icon; size: 16; color: Theme.dim; x: 11; anchors.verticalCenter: parent.verticalCenter }
}
