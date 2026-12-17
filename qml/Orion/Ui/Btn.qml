import QtQuick
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool danger: false
    property bool flat: false
    property bool soft: false      // accent-tinted: an invitation, not the one main action
    property bool busy: false
    signal clicked()
    implicitHeight: 34
    implicitWidth: row.implicitWidth + 28
    radius: Theme.small
    opacity: enabled ? 1 : 0.45
    color: primary ? (ma.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent)
         : danger ? Theme.tint(Theme.bad, ma.containsMouse ? 0.28 : 0.18)
         : soft ? Theme.tint(Theme.accent, ma.containsMouse ? 0.3 : Theme.dark ? 0.18 : 0.24)
         : flat ? (ma.containsMouse ? Theme.hover : "transparent")
         : (ma.containsMouse ? Theme.press : Theme.hover)
    border.width: activeFocus ? 2 : 0
    border.color: primary ? Theme.text : Theme.accent
    scale: ma.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    activeFocusOnTab: true
    Keys.onReturnPressed: if (!busy) clicked()
    Keys.onSpacePressed: if (!busy) clicked()
    readonly property color ink: primary ? Theme.accentInk : danger ? Theme.bad : soft ? Theme.accentText : Theme.text
    Accessible.role: Accessible.Button
    Accessible.name: text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        Spinner { visible: root.busy; size: 15; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        Icon { visible: root.icon !== "" && !root.busy; name: root.icon; size: 16; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        Label { visible: root.text !== ""; text: root.text; color: root.ink; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: !root.busy; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
