import QtQuick
import qs.Common
import qs.DCommon.Settings
import qs.DCommon.Widgets

// A part of a dialog under a heading, which can have buttons of its own.
Column {
    id: root

    property string iconName: ""
    property alias title: label.text
    property alias headerActions: label.actions

    width: parent?.width ?? 0
    spacing: Theme.spacingM

    Row {
        width: parent.width
        spacing: Theme.spacingXS
        z: 1

        DIcon {
            visible: root.iconName !== ""
            name: root.iconName
            size: 16
            color: Theme.primary
            anchors.verticalCenter: parent.verticalCenter
        }

        SettingsSectionLabel {
            id: label
            width: parent.width - (root.iconName !== "" ? 20 : 0)
            // The focus ring of a button reaches over what is below.
            topGap: 0
            bottomGap: 0
        }
    }
}
