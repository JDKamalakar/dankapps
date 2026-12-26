import QtQuick
import qs.Common

Column {
    id: root

    readonly property bool isSettingsCard: true

    property string title: ""
    property string iconName: ""
    property string iconUrl: ""
    default property alias content: contentGroup.data

    width: parent?.width ?? 0
    spacing: 0

    SettingsSectionLabel {
        width: parent.width
        text: root.title
        iconName: root.iconName
        iconUrl: root.iconUrl
        visible: root.title !== ""
    }

    SettingsGroup {
        id: contentGroup
        width: parent.width
    }
}
