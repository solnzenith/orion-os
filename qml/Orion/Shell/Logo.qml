import QtQuick
import Orion.Ui
// The O of Orion in two halves. The same drawing as orion-logo.svg, see art/make_icons.py.
Image {
    id: root
    property real size: 20
    property bool lit: false      // its panel is open
    width: size; height: size
    sourceSize { width: Math.ceil(size * 2); height: Math.ceil(size * 2) }
    source: "logo.svg"
    smooth: true; mipmap: true
    opacity: lit ? 0.75 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
}
