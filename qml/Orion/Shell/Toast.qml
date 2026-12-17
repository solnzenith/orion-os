import QtQuick
import Orion.Ui
Panel {
    id: root
    property var st
    property var note
    signal expired()
    width: 348; height: card.height + 4
    radius: 14
    opacity: 0
    transform: Translate { id: slide; x: 60 }
    NoteCard { id: card; x: 2; y: 2; width: parent.width - 4; note: root.note; st: root.st; plain: true }
    HoverHandler { id: hh }
    ParallelAnimation {
        running: true
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Theme.normal }
        NumberAnimation { target: slide; property: "x"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
    }
    Timer { interval: 5500; running: !hh.hovered; onTriggered: out.start() }
    SequentialAnimation {
        id: out
        ParallelAnimation {
            NumberAnimation { target: root; property: "opacity"; to: 0; duration: Theme.normal }
            NumberAnimation { target: slide; property: "x"; to: 60; duration: Theme.normal; easing.type: Easing.InCubic }
        }
        ScriptAction { script: root.expired() }
    }
}
