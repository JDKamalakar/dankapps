import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Widgets

FloatingWindow {
    id: pipWindow

    property var videoCanvas: null
    readonly property alias videoOutput: pipVideoOutput
    readonly property real videoAspect: (pipVideoOutput.sourceRect.width > 0 && pipVideoOutput.sourceRect.height > 0)
        ? (pipVideoOutput.sourceRect.width / pipVideoOutput.sourceRect.height)
        : (16 / 9)

    visible: VideoService.pipMode && !VideoService.galleryMode
    title: "DUX Video PiP"
    minimumSize: Qt.size(280, Math.round(280 / videoAspect))
    implicitWidth: 460
    implicitHeight: Math.round(460 / videoAspect)
    color: "#000000"

    Item {
        anchors.fill: parent

        HoverHandler {
            id: pipHoverHandler
        }

        VideoOutput {
            id: pipVideoOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectFit
        }

        Rectangle {
            visible: VideoService.activeSubtitleTrack >= 0 && pipWindow.videoCanvas && pipWindow.videoCanvas.subtitleText !== ""
            anchors.bottom: parent.bottom
            anchors.bottomMargin: pipHoverHandler.hovered ? 62 : 12
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 24, pipSubText.implicitWidth + 16)
            height: pipSubText.implicitHeight + 8
            radius: SettingsData.subtitleCornerRadius
            color: SettingsData.subtitleShowContainer ? Qt.alpha(SettingsData.subtitleContainerColor, SettingsData.subtitleContainerOpacity / 100.0) : "transparent"

            Behavior on anchors.bottomMargin { NumberAnimation { duration: 150 } }

            Text {
                id: pipSubText
                anchors.centerIn: parent
                width: parent.width - 16
                text: pipWindow.videoCanvas ? pipWindow.videoCanvas.subtitleText : ""
                color: SettingsData.subtitleTextColor
                font.pixelSize: Math.max(11, Math.round(SettingsData.subtitleFontSize * 0.7))
                font.family: Theme.fontFamily
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                style: SettingsData.subtitleShowContainer ? Text.Normal : Text.Outline
                styleColor: "#000000"
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onPressed: pipWindow.startSystemMove()
            onDoubleClicked: VideoService.togglePip()
        }

        // Top-right back to fullscreen/normal button
        Rectangle {
            id: pipExpandBtn
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 8
            width: 32
            height: 32
            radius: width / 2
            color: pipExpandM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.7)
            border.width: 1
            border.color: pipExpandM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            opacity: pipHoverHandler.hovered ? 1.0 : 0.0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Text { anchors.centerIn: parent; text: "open_in_full"; font.family: "Material Symbols Rounded"; font.pixelSize: 16; color: pipExpandM.containsMouse ? Theme.primary : Theme.surfaceText }
            MouseArea { id: pipExpandM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.togglePip() }
        }

        // Bottom-center grouped playback controls (matching VideoBottomBar)
        RowLayout {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            opacity: pipHoverHandler.hovered ? 1.0 : 0.0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            readonly property int btnSize: 36
            readonly property real outerR: btnSize / 2
            readonly property real innerR: Theme.cornerRadiusS ?? 8

            // Rewind 10s (First)
            Rectangle {
                id: pipBackBtn
                implicitWidth: parent.btnSize
                implicitHeight: parent.btnSize
                topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                topRightRadius: (pipBackM.containsMouse || pipBackM.pressed) ? parent.outerR : parent.innerR
                bottomRightRadius: (pipBackM.containsMouse || pipBackM.pressed) ? parent.outerR : parent.innerR
                color: pipBackM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: pipBackM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: pipBackM.pressed ? 0.94 : (pipBackM.containsMouse ? 1.04 : 1.0)
                Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "replay_10"; font.family: "Material Symbols Rounded"; font.pixelSize: 18; color: pipBackM.containsMouse ? Theme.primary : Theme.surfaceText }
                MouseArea { id: pipBackM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(-10000) }
            }

            // Previous Video (Mid)
            Rectangle {
                id: pipPrevBtn
                visible: VideoService.fileList.length > 1
                implicitWidth: parent.btnSize
                implicitHeight: parent.btnSize
                radius: (pipPrevM.containsMouse || pipPrevM.pressed) ? parent.outerR : parent.innerR
                color: pipPrevM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: pipPrevM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: pipPrevM.pressed ? 0.94 : (pipPrevM.containsMouse ? 1.04 : 1.0)
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "skip_previous"; font.family: "Material Symbols Rounded"; font.pixelSize: 18; color: pipPrevM.containsMouse ? Theme.primary : Theme.surfaceText }
                MouseArea { id: pipPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.prevVideo() }
            }

            // Play / Pause (Mid)
            Rectangle {
                id: pipPlayBtn
                implicitWidth: parent.btnSize + 8
                implicitHeight: parent.btnSize
                radius: (pipPlayM.containsMouse || pipPlayM.pressed) ? parent.outerR : parent.innerR
                color: Qt.alpha(Theme.primary, 0.85)
                scale: pipPlayM.pressed ? 0.94 : (pipPlayM.containsMouse ? 1.04 : 1.0)
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: VideoService.isPlaying ? "pause" : "play_arrow"; font.family: "Material Symbols Rounded"; font.pixelSize: 20; color: Theme.primaryText }
                MouseArea { id: pipPlayM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.isPlaying = !VideoService.isPlaying }
            }

            // Next Video (Mid)
            Rectangle {
                id: pipNextBtn
                visible: VideoService.fileList.length > 1
                implicitWidth: parent.btnSize
                implicitHeight: parent.btnSize
                radius: (pipNextM.containsMouse || pipNextM.pressed) ? parent.outerR : parent.innerR
                color: pipNextM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: pipNextM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: pipNextM.pressed ? 0.94 : (pipNextM.containsMouse ? 1.04 : 1.0)
                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "skip_next"; font.family: "Material Symbols Rounded"; font.pixelSize: 18; color: pipNextM.containsMouse ? Theme.primary : Theme.surfaceText }
                MouseArea { id: pipNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.nextVideo() }
            }

            // Forward 10s (Last)
            Rectangle {
                id: pipFwdBtn
                implicitWidth: parent.btnSize
                implicitHeight: parent.btnSize
                topLeftRadius: (pipFwdM.containsMouse || pipFwdM.pressed) ? parent.outerR : parent.innerR
                bottomLeftRadius: (pipFwdM.containsMouse || pipFwdM.pressed) ? parent.outerR : parent.innerR
                topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                color: pipFwdM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: pipFwdM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: pipFwdM.pressed ? 0.94 : (pipFwdM.containsMouse ? 1.04 : 1.0)
                Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Text { anchors.centerIn: parent; text: "forward_10"; font.family: "Material Symbols Rounded"; font.pixelSize: 18; color: pipFwdM.containsMouse ? Theme.primary : Theme.surfaceText }
                MouseArea { id: pipFwdM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(10000) }
            }
        }
    }
}
