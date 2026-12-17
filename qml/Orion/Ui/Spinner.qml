import QtQuick
import QtQuick.Shapes
Item {
    id: root
    property real size: 20
    property color color: Theme.accent
    implicitWidth: size; implicitHeight: size
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color; strokeWidth: Math.max(1.6, root.size / 10); fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.size / 2; centerY: root.size / 2; radiusX: root.size * 0.4; radiusY: root.size * 0.4; startAngle: 0; sweepAngle: 260 }
        }
        RotationAnimation on rotation { running: root.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 850 }
    }
}
