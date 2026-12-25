import QtQuick

Item {
    property real targetRadius: 0
    property real topLeftRadius: targetRadius
    property real topRightRadius: targetRadius
    property real bottomLeftRadius: targetRadius
    property real bottomRightRadius: targetRadius
    property color targetColor: "transparent"
    property int level: 0
    property bool shadowEnabled: true
    property real borderWidth: 0
    property color borderColor: "transparent"
    property real fallbackOffset: 0
}
