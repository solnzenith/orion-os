import QtQuick
import Orion.Core
Image {
    property string name: ""
    property real size: 32
    width: size; height: size
    sourceSize: Qt.size(Math.round(size * 1.5), Math.round(size * 1.5))
    source: name === "" ? "" : /^(https?|file|image):/.test(name) ? name : Sys.icon(name)
    smooth: true
    mipmap: true
    asynchronous: true
    fillMode: Image.PreserveAspectFit
}
