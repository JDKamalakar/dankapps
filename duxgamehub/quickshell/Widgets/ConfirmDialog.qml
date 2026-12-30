import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services

OverlayDialog {
    id: root

    property string message: ""
    property string confirmText: I18n.tr("Delete", "confirm dialog default confirm button")
    property string confirmIcon: danger ? "delete_forever" : "check"
    property string headerIcon: danger ? "warning" : "help"
    property bool danger: true
    property var coverGame: null
    default property alias body: extraBody.data

    signal confirmed

    function confirm() {
        confirmed();
        close();
    }

    popout: true
    showCancel: false
    primaryActionOverride: root.coverGame ? coverConfirmBtn : confirmBtn
    maximumWidth: coverGame ? 680 : 460
    surfaceColor: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.86, (SettingsData.fsUiTransparency ?? 66) / 100))
    surfaceRadius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
    onAccepted: confirm()

    Row {
        width: parent.width
        spacing: Theme.spacingL

        // Optional game cover on the left (e.g. Uninstall warning popup) — taller full-side cover
        ClippingRectangle {
            id: coverClip
            visible: !!root.coverGame
            width: 176
            height: 264
            radius: SettingsData.fsCoverRadius ?? Theme.cornerRadiusM
            color: Theme.surfaceContainerLow

            GameArt {
                anchors.fill: parent
                game: root.coverGame
                kind: "grid"
                iconSize: 48
            }
        }

        Item {
            width: parent.width - (coverClip.visible ? coverClip.width + parent.spacing : 0)
            height: coverClip.visible ? coverClip.height : rightCol.implicitHeight

            Column {
                id: rightCol
                width: parent.width
                spacing: Theme.spacingM

                // Header with tinted icon badge matching Edit metadata / Environment modals
                Row {
                    width: parent.width
                    spacing: Theme.spacingM

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 12
                        color: root.danger ? Theme.withAlpha(Theme.error, 0.16) : Theme.withAlpha(Theme.primary, 0.16)
                        anchors.verticalCenter: parent.verticalCenter

                        DIcon {
                            anchors.centerIn: parent
                            name: root.headerIcon
                            size: 22
                            color: root.danger ? Theme.error : Theme.primary
                        }
                    }

                    StyledText {
                        text: root.title
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        wrapMode: Text.Wrap
                        width: parent.width - 52
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    visible: root.message !== ""
                    width: parent.width
                    text: root.message
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    wrapMode: Text.Wrap
                    lineHeight: 1.4
                }

                Column {
                    id: extraBody
                    width: parent.width
                    spacing: Theme.spacingS
                    visible: children.length > 0
                }
            }

            // Right-side-only Cancel / Confirm button bar when cover is shown
            Row {
                visible: !!root.coverGame
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 44
                spacing: 4

                StyledButton {
                    id: coverCancelBtn
                    readonly property real outerR: 22
                    readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                    width: Math.round((parent.width - parent.spacing) / 2)
                    height: parent.height
                    topLeftRadius: outerR
                    bottomLeftRadius: outerR
                    topRightRadius: innerR
                    bottomRightRadius: innerR
                    color: Theme.surfaceContainerHighest
                    border.width: visualFocus ? 2 : 1
                    border.color: visualFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.55)
                    onClicked: root.cancelAction()

                    Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    StateLayer { control: coverCancelBtn; stateColor: Theme.surfaceText }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        DIcon { name: "close"; size: 18; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: root.cancelText; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        PadButton { visible: Gamepad.hinting; button: "back"; size: 18; tint: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle {
                            visible: !Gamepad.hinting
                            height: 20
                            width: cCancelHint.implicitWidth + 10
                            radius: 6
                            color: Theme.withAlpha(Theme.surfaceText, 0.12)
                            anchors.verticalCenter: parent.verticalCenter
                            StyledText { id: cCancelHint; anchors.centerIn: parent; text: "Esc"; font.pixelSize: 10; font.weight: Font.DemiBold; color: Theme.surfaceVariantText }
                        }
                    }
                }

                StyledButton {
                    id: coverConfirmBtn
                    readonly property real outerR: 22
                    readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                    readonly property color bg: root.danger ? Theme.error : Theme.primary
                    readonly property color fg: root.danger ? Theme.onError : Theme.onPrimary
                    width: parent.width - coverCancelBtn.width - parent.spacing
                    height: parent.height
                    topLeftRadius: innerR
                    bottomLeftRadius: innerR
                    topRightRadius: outerR
                    bottomRightRadius: outerR
                    color: bg
                    border.width: visualFocus ? 2 : 0
                    border.color: Theme.focusRingColor
                    onClicked: root.confirm()

                    Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    StateLayer { control: coverConfirmBtn; stateColor: coverConfirmBtn.fg }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        DIcon { name: root.confirmIcon; size: 18; color: coverConfirmBtn.fg; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: root.confirmText; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.DemiBold; color: coverConfirmBtn.fg; anchors.verticalCenter: parent.verticalCenter }
                        PadButton { visible: Gamepad.hinting; button: "settings"; size: 18; tint: coverConfirmBtn.fg; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }

    actions: [
        Row {
            visible: !root.coverGame
            width: root.actionWidth
            height: visible ? 44 : 0
            spacing: 4

            StyledButton {
                id: cancelBtn
                readonly property real outerR: 22
                readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                width: Math.round((parent.width - parent.spacing) / 2)
                height: parent.height
                topLeftRadius: outerR
                bottomLeftRadius: outerR
                topRightRadius: innerR
                bottomRightRadius: innerR
                color: Theme.surfaceContainerHighest
                border.width: visualFocus ? 2 : 1
                border.color: visualFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.55)
                onClicked: root.cancelAction()

                Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                StateLayer { control: cancelBtn; stateColor: Theme.surfaceText }

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    DIcon {
                        name: "close"
                        size: 18
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: root.cancelText
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PadButton {
                        visible: Gamepad.hinting
                        button: "back"
                        size: 18
                        tint: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: !Gamepad.hinting
                        height: 20
                        width: confCancelHint.implicitWidth + 10
                        radius: 6
                        color: Theme.withAlpha(Theme.surfaceText, 0.12)
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            id: confCancelHint
                            anchors.centerIn: parent
                            text: "Esc"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }

            StyledButton {
                id: confirmBtn
                readonly property real outerR: 22
                readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                readonly property color bg: root.danger ? Theme.error : Theme.primary
                readonly property color fg: root.danger ? Theme.onError : Theme.onPrimary
                width: parent.width - cancelBtn.width - parent.spacing
                height: parent.height
                topLeftRadius: innerR
                bottomLeftRadius: innerR
                topRightRadius: outerR
                bottomRightRadius: outerR
                color: bg
                border.width: visualFocus ? 2 : 0
                border.color: Theme.focusRingColor
                onClicked: root.confirm()

                Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                StateLayer { control: confirmBtn; stateColor: confirmBtn.fg }

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    DIcon {
                        name: root.confirmIcon
                        size: 18
                        color: confirmBtn.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: root.confirmText
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: confirmBtn.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PadButton {
                        visible: Gamepad.hinting
                        button: "settings"
                        size: 18
                        tint: confirmBtn.fg
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    ]
}
