import QtQuick
import QtQuick.Effects
import qs.Common
import qs.DCommon.Widgets

Item {
    id: root

    readonly property bool isSettingsSectionLabel: true

    property string text: ""
    property string iconName: ""
    property string iconUrl: ""

    Accessible.role: Accessible.StaticText
    Accessible.name: text

    width: parent?.width ?? 0
    height: Math.max(label.implicitHeight, icon.implicitHeight, iconImgWrap.height) + SettingsMetrics.sectionLabelTopGap + SettingsMetrics.sectionLabelBottomGap

    Row {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: (SettingsMetrics.sectionLabelTopGap - SettingsMetrics.sectionLabelBottomGap) / 2
        spacing: Theme.spacingS

        Item {
            id: iconImgWrap
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.iconSizeSmall
            height: Theme.iconSizeSmall
            visible: root.iconUrl !== ""

            Image {
                id: iconImg
                anchors.fill: parent
                source: root.iconUrl
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                smooth: true
                visible: false
            }

            MultiEffect {
                anchors.fill: iconImg
                source: iconImg
                colorization: 1.0
                colorizationColor: Theme.primary
            }
        }

        DIcon {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            visible: root.iconUrl === "" && root.iconName !== ""
            name: root.iconName
            size: Theme.iconSizeSmall
            color: Theme.primary
        }

        StyledText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: (root.iconUrl !== "" || root.iconName !== "") ? (parent.width - Theme.iconSizeSmall - parent.spacing) : parent.width
            text: root.text
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.primary
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignLeft
        }
    }
}
