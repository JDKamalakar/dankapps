import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services

Item {
    id: root

    property bool shown: true

    z: 1000
    visible: bar.opacity > 0

    Rectangle {
        id: bar

        readonly property bool showing: ToastService.active && root.shown
        readonly property color accentColor: ToastService.isError ? Theme.error : Theme.primary

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.spacingL + (showing ? 0 : -Theme.spacingS)
        height: 46
        width: Math.min(parent.width - Theme.spacingXL * 2, contentRow.implicitWidth + Theme.spacingM * 2 + 8)
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.94)
        border.width: 1
        border.color: Theme.withAlpha(accentColor, 0.45)
        opacity: showing ? 1 : 0
        scale: showing ? 1 : 0.94

        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        Behavior on anchors.topMargin {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }

        Row {
            id: contentRow

            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingS

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 14
                color: Theme.withAlpha(bar.accentColor, 0.16)

                DIcon {
                    anchors.centerIn: parent
                    name: ToastService.iconName || (ToastService.isError ? "error" : "check_circle")
                    size: 17
                    color: bar.accentColor
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: ToastService.message
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
                wrapMode: Text.NoWrap
                maximumLineCount: 1
                elide: Text.ElideRight
            }

            PadButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: Gamepad.hinting && ToastService.actionLabel !== ""
                button: "play"
                tint: bar.accentColor
            }

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: ToastService.actionLabel !== ""
                text: ToastService.actionLabel
                buttonHeight: Theme.buttonHeightXS
                variant: "tonal"
                focusPolicy: Qt.NoFocus
                onClicked: ToastService.runAction()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: ToastService.dismiss()
        }
    }
}
