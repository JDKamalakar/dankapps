import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

FocusScope {
    id: root

    property bool open: VideoService.folderPlayPromptOpen
    property string targetFolder: VideoService.pendingFolderPromptPath
    property int totalVideos: VideoService.pendingFolderVideoCount

    anchors.fill: parent
    visible: opacity > 0
    opacity: open ? 1.0 : 0.0
    focus: open
    z: 100

    onOpenChanged: {
        if (open) forceActiveFocus();
    }

    Keys.onEscapePressed: event => {
        VideoService.confirmFolderPlay(false);
        event.accepted = true;
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.shortDuration
            easing.type: Easing.InOutQuad
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, M3E.scrimModal)

        MouseArea {
            anchors.fill: parent
            onClicked: VideoService.confirmFolderPlay(false)
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 32)
        implicitHeight: contentCol.implicitHeight + Theme.spacingXL * 2
        radius: Theme.cornerRadiusXL
        color: Theme.surfaceContainer
        border.color: Theme.outlineMedium ?? Theme.outlineVariant
        border.width: 1

        ElevationShadow {
            anchors.fill: parent
            z: -1
            targetRadius: parent.radius
            targetColor: parent.color
            level: Style.elevationLevel3
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            id: contentCol
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingM

                Rectangle {
                    width: 40
                    height: 40
                    radius: 20
                    color: Theme.primaryContainer
                    Layout.alignment: Qt.AlignVCenter

                    DIcon {
                        anchors.centerIn: parent
                        name: "playlist_play"
                        size: 24
                        color: Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: "Play Multiple Videos?"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.surfaceText
                    }

                    StyledText {
                        text: "This folder contains " + root.totalVideos + " video files."
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "Would you like to play all videos as a playlist or play only the selected video?"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
                wrapMode: Text.WordWrap
            }

            // Custom Segmented Group Button (LiveChart style)
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacingS
                spacing: 4
                readonly property real outerR: 20
                readonly property real innerR: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (selMouse.containsMouse || selMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (selMouse.containsMouse || selMouse.pressed) ? parent.outerR : parent.innerR
                    color: selMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65)
                    border.width: 1
                    border.color: Theme.outlineMedium ?? Theme.outlineVariant
                    scale: selMouse.pressed ? 0.96 : 1.0
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "play_circle"; size: 16; color: Theme.surfaceText }
                        StyledText { text: "Play Selected"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText }
                    }

                    MouseArea {
                        id: selMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.confirmFolderPlay(false)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    topLeftRadius: (allMouse.containsMouse || allMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (allMouse.containsMouse || allMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: allMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.primary, 0.14)
                    border.width: 1
                    border.color: Theme.primary
                    scale: allMouse.pressed ? 0.96 : 1.0
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "playlist_play"; size: 16; color: Theme.primary }
                        StyledText { text: "Play All"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary }
                    }

                    MouseArea {
                        id: allMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.confirmFolderPlay(true)
                    }
                }
            }
        }
    }
}
