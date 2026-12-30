import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property string pathData: ""
    property bool filled: false
    property color iconColor: "white"
    property real iconSize: 28
    property real viewBoxSize: 24
    property real strokeWidth: 1.5
    property int duration: 220

    readonly property real _scaleFactor: viewBoxSize > 0 ? iconSize / viewBoxSize : 1

    implicitWidth: iconSize
    implicitHeight: iconSize
    width: iconSize
    height: iconSize

    // Layer 1: Outline state
    Item {
        anchors.centerIn: parent
        width: root.viewBoxSize
        height: root.viewBoxSize
        opacity: root.filled ? 0 : 1
        scale: (root.filled ? 1.1 : 1.0) * root._scaleFactor
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation {
                duration: root.duration
                easing.type: Easing.InOutQuad
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.duration + 40
                easing.type: Easing.OutBack
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.iconColor
                strokeWidth: root.strokeWidth
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap

                PathSvg {
                    path: root.pathData
                }
            }
        }
    }

    // Layer 2: Filled state
    Item {
        anchors.centerIn: parent
        width: root.viewBoxSize
        height: root.viewBoxSize
        opacity: root.filled ? 1 : 0
        scale: (root.filled ? 1.0 : 0.85) * root._scaleFactor
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation {
                duration: root.duration
                easing.type: Easing.InOutQuad
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.duration + 40
                easing.type: Easing.OutBack
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.iconColor
                strokeColor: "transparent"
                strokeWidth: 0

                PathSvg {
                    path: root.pathData
                }
            }
        }
    }
}
