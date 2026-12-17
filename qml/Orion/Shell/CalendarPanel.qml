import QtQuick
import Orion.Ui
Item {
    id: root
    property var st
    width: 348
    height: cal.height + (st.notes.length ? list.height + 12 : 0)
    property int shift: 0
    function reset() { shift = 0 }
    readonly property date first: new Date(st.now.getFullYear(), st.now.getMonth() + shift, 1)
    readonly property int lead: (first.getDay() + 6) % 7

    Panel {
        id: list
        visible: st.notes.length > 0
        width: parent.width
        height: Math.min(330, col.height + 58)
        Label { x: 18; y: 14; text: "Notifications"; font.weight: Font.DemiBold; font.pixelSize: 14 }
        Btn { anchors.right: parent.right; anchors.rightMargin: 12; y: 8; implicitHeight: 28; flat: true; text: "Clear all"; onClicked: { for (const n of st.notes.slice()) st.dismissNote(n) } }
        Scroll {
            x: 10; y: 46; width: parent.width - 20; height: parent.height - 56
            Column { id: col; width: parent.width; spacing: 6
                Repeater { model: st.notes; NoteCard { required property var modelData; width: col.width; note: modelData; st: root.st } } }
        }
    }
    Panel {
        id: cal
        anchors.bottom: parent.bottom
        width: parent.width; height: 366
        Label { x: 20; y: 16; text: Theme.clock(st.now); font.pixelSize: 34; font.weight: Font.Light }
        Label { x: 20; y: 58; text: Qt.formatDate(st.now, "dddd, d MMMM"); dim: true }
        Rectangle { x: 20; y: 86; width: parent.width - 40; height: 1; color: Theme.line }
        Label { x: 20; y: 97; height: 30; text: Qt.formatDate(root.first, "MMMM yyyy"); font.weight: Font.DemiBold }
        Row { anchors.right: parent.right; anchors.rightMargin: 14; y: 96
            IconBtn { icon: "left"; tip: "Previous month"; onClicked: root.shift-- }
            IconBtn { icon: "right"; tip: "Next month"; onClicked: root.shift++ } }
        Grid {
            x: 14; y: 134; columns: 7
            Repeater { model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]; Label { required property string modelData; width: 45.7; height: 24; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 11; dim: true } }
            Repeater {
                model: 42
                Item {
                    required property int index
                    readonly property date day: new Date(root.first.getFullYear(), root.first.getMonth(), index - root.lead + 1)
                    readonly property bool today: day.toDateString() === st.now.toDateString()
                    width: 45.7; height: 33
                    Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: parent.today ? Theme.accent : "transparent" }
                    Label { anchors.centerIn: parent; text: parent.day.getDate(); color: parent.today ? Theme.accentInk : parent.day.getMonth() === root.first.getMonth() ? Theme.text : Theme.faint; opacity: parent.today || parent.day.getMonth() === root.first.getMonth() ? 1 : 0.55; font.weight: parent.today ? Font.Bold : Font.Normal }
                }
            }
        }
    }
}
