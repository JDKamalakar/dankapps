import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    implicitHeight: Style.buttonHeightM
    implicitWidth: contentRow.implicitWidth + Style.spacingM * 2
    radius: Style.cornerRadiusXL
    color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
    border.color: Style.withAlpha(Style.primary, 0.22)
    border.width: 1

    ElevationShadow {
        anchors.fill: parent
        z: -1
        targetRadius: parent.radius
        targetColor: parent.color
        level: Style.elevationLevel2
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: M3E.groupGap

        // Counter badge e.g. "2 / 5" if playlist has multiple files - Click opens Playlist Drawer
        Rectangle {
            id: counterBadge
            visible: VideoService.fileList.length > 1
            implicitHeight: Style.buttonHeightXS
            implicitWidth: counterRow.implicitWidth + Style.spacingM * 2
            radius: height / 2
            color: counterMouse.containsMouse || VideoService.playlistDrawerOpen ? Theme.primaryContainer : Theme.foregroundColor(Theme.surfaceContainerHighest, true)
            border.color: counterMouse.containsMouse || VideoService.playlistDrawerOpen ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.2)
            border.width: Style.outlineWidth
            Layout.alignment: Qt.AlignVCenter

            Behavior on color {
                DColorAnim { duration: Theme.shortDuration }
            }

            RowLayout {
                id: counterRow
                anchors.centerIn: parent
                spacing: 4

                DIcon {
                    name: "playlist_play"
                    size: 16
                    color: counterBadge.color === Theme.primaryContainer ? Theme.primary : Theme.surfaceVariantText
                }

                StyledText {
                    id: counterText
                    text: (VideoService.currentIndex + 1) + " / " + VideoService.fileList.length
                    font.pixelSize: Style.fontSizeSmall
                    font.weight: Font.Medium
                    color: counterBadge.color === Theme.primaryContainer ? Theme.primary : Theme.surfaceVariantText
                }
            }

            MouseArea {
                id: counterMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: VideoService.uiLocked ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: {
                    if (!VideoService.uiLocked) {
                        VideoService.playlistDrawerOpen = !VideoService.playlistDrawerOpen;
                    }
                }
            }
        }
    }
}
