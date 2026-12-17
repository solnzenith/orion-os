import QtQuick
Text {
    property bool dim: false
    color: dim ? Theme.dim : Theme.text
    font.family: Theme.font
    font.pixelSize: 13
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
