import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root
    signal rightClicked(string filePath, string fileName, real winX, real winY)
    property bool isMenuOpen: false
    property var contextPaths: []
    readonly property bool isSelected: VideoService.isSelected(root.filePath)

    required property var modelData
    required property int index
    property real itemSize: 180
    property bool isFirstInGroup: index === 0
    property bool isLastInGroup: false

    width: itemSize
    height: SettingsData.thumbnailAspectRatio === "rectangle" ? Math.round(itemSize * 0.5625) : itemSize

    readonly property string filePath: modelData.path || ""
    readonly property string fileName: modelData.name || ""
    readonly property string thumbnailPath: (SettingsData.customVideoThumbnails && SettingsData.customVideoThumbnails[root.filePath]) ? SettingsData.customVideoThumbnails[root.filePath] : (modelData.thumbnail || "")

    ClippingRectangle {
        id: card
        anchors.fill: parent
        topLeftRadius: (thumbnailMouse.containsMouse || root.isMenuOpen) ? Style.cornerRadiusXL : (root.isFirstInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        bottomLeftRadius: (thumbnailMouse.containsMouse || root.isMenuOpen) ? Style.cornerRadiusXL : (root.isFirstInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        topRightRadius: (thumbnailMouse.containsMouse || root.isMenuOpen) ? Style.cornerRadiusXL : (root.isLastInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        bottomRightRadius: (thumbnailMouse.containsMouse || root.isMenuOpen) ? Style.cornerRadiusXL : (root.isLastInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        color: thumbnailMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        border.color: thumbnailMouse.containsMouse ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.2)
        border.width: 1
        Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        scale: thumbnailMouse.containsMouse ? 1.02 : 1.0
        transform: Translate {
            y: thumbnailMouse.containsMouse ? -3 : 0
            Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // Thumbnail or Video Preview / Placeholder
        Item {
            anchors.fill: parent

            // Selection Frame Tint (behind inset thumbnail)
            Rectangle {
                anchors.fill: parent
                topLeftRadius: card.topLeftRadius
                topRightRadius: card.topRightRadius
                bottomLeftRadius: card.bottomLeftRadius
                bottomRightRadius: card.bottomRightRadius
                color: root.isSelected
                    ? Theme.withAlpha(Theme.primary, thumbnailMouse.containsMouse ? 0.42 : 0.34)
                    : (root.isMenuOpen ? Theme.withAlpha(Theme.primary, 0.42) : "transparent")
                Behavior on color { DColorAnim { duration: Theme.shortDuration } }
            }

            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: (root.isSelected || root.isMenuOpen) ? 10 : 0
                radius: (root.isSelected || root.isMenuOpen) ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4)
                color: "transparent"

                Behavior on anchors.margins {
                    DAnim {
                        duration: Theme.shortDuration
                        easing.bezierCurve: Theme.expressiveCurves.standard
                    }
                }

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: root.thumbnailPath ? ("file://" + root.thumbnailPath) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    readonly property int thumbTier: root.itemSize <= 128 ? 256 : (root.itemSize <= 256 ? 512 : 1024)
                    sourceSize.width: thumbTier
                    sourceSize.height: thumbTier
                    visible: status === Image.Ready
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.surfaceContainerHighest
                visible: !thumbImg.visible

                DIcon {
                    anchors.centerIn: parent
                    name: "movie"
                    size: 40
                    color: Theme.withAlpha(Theme.surfaceVariantText, 0.5)
                }
            }

            // Selection Check Badge (Top-left)
            Rectangle {
                id: selectBadge
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: (root.isSelected || root.isMenuOpen) ? 14 : 8
                width: 22
                height: 22
                radius: 11
                visible: VideoService.selectionMode || thumbnailMouse.containsMouse
                color: root.isSelected ? Theme.primary : Theme.withAlpha("#000000", 0.55)
                border.color: root.isSelected ? Theme.primary : Theme.withAlpha("#ffffff", 0.7)
                border.width: 1.5

                Behavior on anchors.margins {
                    DAnim {
                        duration: Theme.shortDuration
                        easing.bezierCurve: Theme.expressiveCurves.standard
                    }
                }

                DIcon {
                    anchors.centerIn: parent
                    visible: root.isSelected
                    name: "check"
                    size: 13
                    color: Theme.onPrimary || "#ffffff"
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: VideoService.toggleSelect(root.filePath)
                }
            }

            // Video Play Badge (Bottom-right)
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 26
                height: 26
                radius: 13
                color: Theme.withAlpha("#000000", 0.65)
                border.color: Theme.withAlpha("#ffffff", 0.2)
                border.width: 1

                DIcon {
                    anchors.centerIn: parent
                    name: "play_arrow"
                    size: 16
                    color: "#ffffff"
                }
            }
        }

        DTooltipHost { target: root; hoverArea: thumbnailMouse; text: root.fileName; side: "bottom" }

        MouseArea {
            id: thumbnailMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    const pt = thumbnailMouse.mapToItem(null, mouse.x, mouse.y);
                    root.rightClicked(root.filePath, root.fileName, pt.x, pt.y);
                } else if (VideoService.selectionMode || (mouse.modifiers & Qt.ControlModifier)) {
                    VideoService.toggleSelect(root.filePath);
                } else {
                    VideoService.openVideoFromGallery(root.filePath, root.contextPaths);
                }
            }
        }
    }
}
