import QtQuick
// Marks an app that isn't a Windows one: "Linux" or "Android". Windows apps are the default and carry no mark.
Rectangle {
    property string text: ""
    visible: text !== ""
    width: visible ? t.implicitWidth + 12 : 0; height: 17; radius: 5
    color: text === "Android" ? Theme.tint(Theme.good, 0.16) : Theme.press
    Label { id: t; anchors.centerIn: parent; text: parent.text; font.pixelSize: 10; font.weight: Font.DemiBold; color: parent.text === "Android" ? Theme.good : Theme.dim }
}
