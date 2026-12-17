import QtQuick
import Orion.Ui
Rectangle {
    id: root
    property var note
    property var st
    property bool plain: false
    height: body.implicitHeight + 24
    radius: 12
    color: plain ? "transparent" : Theme.hover
    HoverHandler { id: h }
    AppIcon { x: 12; y: 13; size: 30; name: root.note.icon || "orion-settings" }
    Column {
        id: body
        x: 54; y: 12; width: parent.width - 86; spacing: 3
        Label { width: parent.width; text: root.note.title; font.weight: Font.DemiBold }
        Label { width: parent.width; visible: text !== ""; text: root.note.body; dim: true; wrapMode: Text.Wrap; maximumLineCount: 4 }
        Row {
            visible: (root.note.actions || []).length > 0; spacing: 6; topPadding: 5
            Repeater { model: root.note.actions || []; Btn { required property var modelData; implicitHeight: 28; text: modelData.text; onClicked: st.noteAction(root.note, modelData) } }
        }
    }
    IconBtn { anchors.right: parent.right; anchors.rightMargin: 6; y: 8; size: 24; iconSize: 13; icon: "close"; tip: "Dismiss"; opacity: h.hovered ? 1 : 0.4; onClicked: st.dismissNote(root.note) }
}
