import QtQuick
import qs.DCommon.Common

DActionButton {
    id: root

    property bool busy: false

    iconName: busy ? "" : "refresh"
    Accessible.name: tooltipText || I18n.tr("Refresh")
    enabled: !busy

    DLoadingIndicator {
        anchors.centerIn: parent
        size: root.iconSize
        color: root.iconColor
        running: root.busy && root.visible
        visible: root.busy
    }
}
