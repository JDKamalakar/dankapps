import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    property var flickable: null // kept for compatibility, unused with ListView virtualization
    property var imageItem: null
    property real tileSize: 160
    property real customWidth: -1
    property real customHeight: -1
    property bool isTrashMode: false
    property string thumbnailLayout: SettingsData.galleryThumbnailLayout
    property bool isFirstInGroup: false
    property bool isLastInGroup: false
    property int masonryColumn: -1
    property var navigationPaths: []

    width: customWidth > 0 ? customWidth : tileSize
    height: customHeight > 0 ? customHeight : (thumbnailLayout === "masonry"
        ? width / Math.max(0.25, Math.min(4, imageAspectRatio))
        : tileSize)

    readonly property bool isSelected: imageItem ? ImageService.isSelected(imageItem.path) : false
    readonly property bool isRangePreview: imageItem ? ImageService.isRangePreview(imageItem.path) : false
    readonly property bool isFav: imageItem ? ImageService.isFavorite(imageItem.path) : false
    readonly property bool isSelectionMode: ImageService.gallerySelectedCount > 0
    readonly property bool isCardHovered: cardHover.hovered || contextMenu.visible
    readonly property bool isVideo: (imageItem && imageItem.isVideo) || (imageItem && ImageService.isVideoFile(imageItem.path))
    readonly property real imageAspectRatio: thumbImg.status === Image.Ready && thumbImg.implicitHeight > 0
        ? thumbImg.implicitWidth / thumbImg.implicitHeight
        : 1

    ClippingRectangle {
        id: card
        anchors.fill: parent
        topLeftRadius: root.isCardHovered ? Style.cornerRadiusXL : (root.isFirstInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        bottomLeftRadius: root.isCardHovered ? Style.cornerRadiusXL : (root.isFirstInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        topRightRadius: root.isCardHovered ? Style.cornerRadiusXL : (root.isLastInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        bottomRightRadius: root.isCardHovered ? Style.cornerRadiusXL : (root.isLastInGroup ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4))
        color: root.isCardHovered ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        border.width: 1
        border.color: root.isCardHovered ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.2)

        Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on color { DColorAnim { duration: Style.shortDuration } }
        Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

        scale: root.isCardHovered ? 1.02 : 1.0
        transform: Translate {
            y: root.isCardHovered ? -3 : 0
            Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        HoverHandler {
            id: cardHover
        }

        HoverHandler {
            id: rangeHover
            acceptedModifiers: Qt.ShiftModifier
            onHoveredChanged: {
                if (root.isTrashMode || !root.imageItem)
                    return;
                if (hovered)
                    ImageService.previewSelectionRange(root.imageItem.path, root.navigationPaths);
                else if (ImageService.rangePreviewTargetPath === root.imageItem.path)
                    ImageService.clearSelectionRangePreview();
            }
        }

        Image {
            id: thumbImg
            anchors.fill: parent
            anchors.margins: (root.isSelected || contextMenu.visible) ? 10 : 0
            visible: false
            Behavior on anchors.margins {
                DAnim {
                    duration: Theme.shortDuration
                    easing.bezierCurve: Theme.expressiveCurves.standard
                }
            }
            fillMode: (root.customWidth > 0 || root.thumbnailLayout === "crop") ? Image.PreserveAspectCrop : Image.PreserveAspectFit
            asynchronous: true
            cache: true
            readonly property int thumbTier: root.tileSize <= 128 ? 256 : (root.tileSize <= 256 ? 512 : 1024)
            source: {
                if (!root.imageItem) return ""
                if (root.isVideo) return root.imageItem.thumbnail ? ("file://" + root.imageItem.thumbnail) : ""
                if (thumbTier > 256) return "file://" + root.imageItem.path
                if (root.imageItem.thumbnail) return "file://" + root.imageItem.thumbnail
                return "file://" + root.imageItem.path
            }
            sourceSize.width: thumbTier
            sourceSize.height: thumbTier
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.surfaceContainerHighest
            visible: root.isVideo && thumbImg.status !== Image.Ready

            DIcon {
                anchors.centerIn: parent
                name: "movie"
                size: 36
                color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
            }
        }

        // Video Play Badge (Bottom-right)
        Rectangle {
            visible: root.isVideo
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

        Rectangle {
            id: thumbMask
            anchors.fill: thumbImg
            radius: (root.isSelected || contextMenu.visible) ? Style.cornerRadiusM : (Style.cornerRadiusXS ?? 4)
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: thumbImg
            source: thumbImg
            maskEnabled: true
            maskSource: thumbMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        // Selection Border & Highlight Tint Overlay
        Rectangle {
            id: selectionOverlay
            anchors.fill: parent
            topLeftRadius: card.topLeftRadius
            topRightRadius: card.topRightRadius
            bottomLeftRadius: card.bottomLeftRadius
            bottomRightRadius: card.bottomRightRadius
            color: root.isSelected
                ? Theme.withAlpha(Theme.primary, root.isCardHovered ? 0.42 : 0.34)
                : (contextMenu.visible ? Theme.withAlpha(Theme.primary, 0.42) : (root.isRangePreview ? Theme.withAlpha(Theme.primary, 0.12) : "transparent"))
            border.color: root.isSelected
                ? Theme.primary
                : (root.isRangePreview ? Theme.withAlpha(Theme.primary, 0.6) : (root.isCardHovered ? Theme.withAlpha(Theme.surfaceText, 0.4) : "transparent"))
            border.width: root.isSelected ? 0 : (root.isRangePreview ? 2 : (root.isCardHovered ? 1 : 0))

            Behavior on color { ColorAnimation { duration: Theme.shortDuration } }
            Behavior on border.color { ColorAnimation { duration: Theme.shortDuration } }
        }

        // Dark gradient overlay removed per user request

        // Selection Checkbox (Top-Left)
        Rectangle {
            id: selectBtn
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: Style.spacingS
            width: Style.iconSize
            height: Style.iconSize
            radius: height / 2
            visible: root.isSelected || root.isSelectionMode
            color: root.isSelected
                ? (selectMouse.containsMouse ? Theme.primaryContainer : Theme.primary)
                : (selectMouse.containsMouse ? Theme.withAlpha(Theme.scrimColor, 0.6) : Theme.withAlpha(Theme.scrimColor, 0.35))
            border.color: root.isSelected
                ? Theme.primary
                : (selectMouse.containsMouse ? Theme.surfaceText : Theme.withAlpha(Theme.surfaceText, 0.8))
            border.width: root.isSelected ? 0 : 1.5
            scale: selectMouse.pressed ? 0.9 : (selectMouse.containsMouse ? 1.1 : 1.0)

            Behavior on color { ColorAnimation { duration: Theme.shortDuration } }
            Behavior on border.color { ColorAnimation { duration: Theme.shortDuration } }
            Behavior on scale { NumberAnimation { duration: Theme.shortDuration; easing.type: Theme.standardEasing } }

            DIcon {
                anchors.centerIn: parent
                visible: root.isSelected
                name: "check"
                size: Style.iconSizeSmall
                color: root.isSelected && selectMouse.containsMouse ? Theme.onPrimaryContainer : Theme.primaryText
            }

            MouseArea {
                id: selectMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (!root.imageItem)
                        return;
                    if (!root.isTrashMode && (mouse.modifiers & Qt.ShiftModifier))
                        ImageService.selectRange(root.imageItem.path, root.navigationPaths);
                    else
                        ImageService.toggleSelect(root.imageItem.path);
                }
            }
        }

        // Top-Right Action Button: Restore (Trash mode) or Favorite Heart (Normal)
        Rectangle {
            id: actionBtn
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Style.spacingS
            width: Style.iconSize
            height: Style.iconSize
            radius: height / 2
            visible: !root.isTrashMode && root.isFav
            color: actionMouse.containsMouse ? Theme.withAlpha(Theme.scrimColor, 0.6) : Theme.withAlpha(Theme.scrimColor, 0.35)
            scale: actionMouse.pressed ? 0.9 : (actionMouse.containsMouse ? 1.1 : 1.0)

            Behavior on color { ColorAnimation { duration: Theme.shortDuration } }
            Behavior on scale { NumberAnimation { duration: Theme.shortDuration; easing.type: Theme.standardEasing } }

            DIcon {
                anchors.centerIn: parent
                name: root.isTrashMode ? "restore" : "favorite"
                filled: !root.isTrashMode && root.isFav
                size: Style.iconSizeSmall
                color: root.isTrashMode
                    ? (actionMouse.containsMouse ? Theme.surfaceText : Theme.withAlpha(Theme.surfaceText, 0.8))
                    : (root.isFav
                        ? (actionMouse.containsMouse ? Qt.lighter(Theme.error, 1.2) : Theme.error)
                        : (actionMouse.containsMouse ? Theme.surfaceText : Theme.withAlpha(Theme.surfaceText, 0.8)))
            }

            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!root.imageItem) return
                    if (root.isTrashMode) {
                        ImageService.restoreFromTrash(root.imageItem)
                    } else {
                        ImageService.toggleFavorite(root.imageItem.path)
                    }
                }
            }
        }

        // Bottom-Left Cloud-only indicator (Google Photos full media not yet cached locally)
        Rectangle {
            readonly property bool isCloudItem: !!(root.imageItem && root.imageItem.path && root.imageItem.path.indexOf("/dankview/gphotos/") !== -1)
            readonly property bool isFullCached: !!(root.imageItem && (root.imageItem.fullCached || ImageService.gphotosCachedPaths[root.imageItem.path]))
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: Style.spacingS
            width: 20
            height: 20
            radius: 10
            visible: isCloudItem && !isFullCached
            color: Theme.withAlpha(Theme.scrimColor, 0.55)

            DIcon {
                anchors.centerIn: parent
                name: "cloud"
                size: 12
                color: "#FFFFFF"
                opacity: 0.92
            }
        }

        // Bottom-Right Video Indicator Badge
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: Style.spacingS
            width: 24
            height: 24
            radius: 12
            visible: root.isVideo
            color: Theme.withAlpha(Theme.scrimColor, 0.65)

            DIcon {
                anchors.centerIn: parent
                name: "play_arrow"
                size: 16
                color: "#FFFFFF"
                filled: true
            }
        }

        DTooltipHost {
            target: root
            hoverArea: thumbMouse
            text: root.imageItem ? (root.imageItem.name || "") : ""
            side: "bottom"
        }

        // Body Click to Open in Viewer or Toggle Selection
        MouseArea {
            id: thumbMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            z: -1
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (root.imageItem) {
                        contextMenu.x = mouse.x;
                        contextMenu.y = mouse.y;
                        contextMenu.open();
                    }
                    return;
                }
                if (root.imageItem) {
                    if (!root.isTrashMode && (mouse.modifiers & Qt.ShiftModifier))
                        ImageService.selectRange(root.imageItem.path, root.navigationPaths)
                    else if (root.isSelectionMode) ImageService.toggleSelect(root.imageItem.path)
                    else ImageService.openImageFromGallery(root.imageItem.path, root.imageItem.thumbnail || "", root.navigationPaths)
                }
            }
        Popup {
            id: contextMenu
            modal: false
            focus: true
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            padding: 12
            width: 224
            background: Rectangle {
                radius: Theme.cornerRadiusXL
                color: "transparent"
                border.width: 1
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
                clip: true

                ShaderEffectSource {
                    id: menuBlurSrc
                    anchors.fill: parent
                    sourceItem: root
                    sourceRect: Qt.rect(contextMenu.x, contextMenu.y, contextMenu.width, contextMenu.height)
                    live: contextMenu.visible
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: menuBlurSrc
                    blurEnabled: true
                    blur: 0.85
                    blurMax: 32
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theme.withAlpha(Theme.surfaceContainer, 0.45)
                }
            }

            contentItem: ColumnLayout {
                spacing: 4
                readonly property real outerR: Theme.cornerRadiusXL
                readonly property real innerR: 4

                Repeater {
                    model: root.isTrashMode ? [
                        { label: "Restore", icon: "restore", action: "restore", danger: false },
                        { label: root.isSelected ? "Deselect" : "Select", icon: "check_circle", action: "select", danger: false },
                        { label: "Delete Permanently", icon: "delete_forever", action: "delete_forever", danger: true }
                    ] : [
                        { label: "Open", icon: "open_in_new", action: "open", danger: false },
                        { label: "Open with...", icon: "apps", action: "open_with", danger: false },
                        { label: root.isSelected ? "Deselect" : "Select", icon: "check_circle", action: "select", danger: false },
                        { label: root.isFav ? "Unfavorite" : "Favorite", icon: "favorite", action: "fav", danger: false },
                        { label: "Copy path", icon: "content_copy", action: "copy", danger: false },
                        { label: "Move to Trash", icon: "delete", action: "trash", danger: true }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === (root.isTrashMode ? 2 : 5)
                        Layout.fillWidth: true
                        implicitHeight: 38
                        topLeftRadius: itemMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                        topRightRadius: itemMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                        bottomLeftRadius: itemMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                        bottomRightRadius: itemMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                        color: itemMouse.containsMouse
                            ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65))
                            : Theme.withAlpha(Theme.surfaceContainerHigh, 0.35)
                        border.width: 1
                        border.color: itemMouse.containsMouse
                            ? (modelData.danger ? Theme.error : Theme.primary)
                            : (Theme.outlineMedium ?? Theme.outlineVariant)
                        scale: itemMouse.pressed ? 0.97 : (itemMouse.containsMouse ? 1.02 : 1.0)

                        Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on color { DColorAnim { duration: Theme.shortDuration } }
                        Behavior on border.color { DColorAnim { duration: Theme.shortDuration } }
                        Behavior on scale { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.fastSpatial } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            spacing: Theme.spacingS

                            DIcon {
                                name: modelData.icon
                                size: 16
                                color: modelData.danger ? Theme.error : Theme.primary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: modelData.danger ? Theme.error : Theme.surfaceText
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                contextMenu.close();
                                if (!root.imageItem) return;
                                if (modelData.action === "open") {
                                    ImageService.openImageFromGallery(root.imageItem.path, root.imageItem.thumbnail || "", [root.imageItem.path]);
                                } else if (modelData.action === "open_with") {
                                    ImageService.openWithDialog([root.imageItem.path]);
                                } else if (modelData.action === "select") {
                                    ImageService.toggleSelect(root.imageItem.path);
                                } else if (modelData.action === "fav") {
                                    ImageService.toggleFavorite(root.imageItem.path);
                                } else if (modelData.action === "copy") {
                                    Quickshell.execDetached(["wl-copy", root.imageItem.path]);
                                } else if (modelData.action === "trash") {
                                    ImageService.gallerySelectedFiles = ({ [root.imageItem.path]: true });
                                    ImageService.trashSelected();
                                } else if (modelData.action === "restore") {
                                    thumbRestoreConfirmPopup.open();
                                } else if (modelData.action === "delete_forever") {
                                    thumbDeleteConfirmPopup.open();
                                }
                            }
                        }
                    }
                }
            }
        }
        }

        Popup {
            id: thumbDeleteConfirmPopup
            modal: true
            focus: true
            anchors.centerIn: Overlay.overlay
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            padding: Theme.spacingXL
            width: 720
            background: Rectangle {
                radius: Theme.cornerRadiusXL
                color: Theme.surfaceContainer
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
            }

            contentItem: ColumnLayout {
                spacing: Theme.spacingM

                RowLayout {
                    spacing: Theme.spacingS
                    DIcon { name: "delete_forever"; size: Theme.iconSizeMedium; color: Theme.error }
                    StyledText {
                        text: "Delete permanently?"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "This item will be permanently deleted and cannot be recovered."
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 680
                    Layout.preferredHeight: 380
                    Layout.maximumWidth: 680
                    Layout.maximumHeight: 380

                    AnimatedImage {
                        id: thumbDelAnim
                        anchors.fill: parent
                        source: thumbDeleteConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Delete_Permanantly.webp" : ""
                        playing: thumbDeleteConfirmPopup.visible
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    Rectangle {
                        id: thumbDelMask
                        anchors.fill: parent
                        radius: Theme.cornerRadiusL
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: thumbDelAnim
                        maskEnabled: true
                        maskSource: thumbDelMask
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property real outerR: Style.buttonHeightS / 2
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Style.buttonHeightS
                        topLeftRadius: parent.outerR
                        bottomLeftRadius: parent.outerR
                        topRightRadius: (cancelThumbDelMouse.containsMouse || cancelThumbDelMouse.pressed) ? parent.outerR : parent.innerR
                        bottomRightRadius: (cancelThumbDelMouse.containsMouse || cancelThumbDelMouse.pressed) ? parent.outerR : parent.innerR
                        color: cancelThumbDelMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.outlineMedium ?? Theme.outlineVariant

                        Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: cancelThumbDelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: thumbDeleteConfirmPopup.close()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Style.buttonHeightS
                        topLeftRadius: (confirmThumbDelMouse.containsMouse || confirmThumbDelMouse.pressed) ? parent.outerR : parent.innerR
                        bottomLeftRadius: (confirmThumbDelMouse.containsMouse || confirmThumbDelMouse.pressed) ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR
                        bottomRightRadius: parent.outerR
                        color: confirmThumbDelMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
                        border.width: 1
                        border.color: Theme.error

                        Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "delete_forever"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Delete"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: confirmThumbDelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                thumbDeleteConfirmPopup.close();
                                if (root.imageItem)
                                    ImageService.deletePermanentlyFromTrash(root.imageItem);
                            }
                        }
                    }
                }
            }
        }

        Popup {
            id: thumbRestoreConfirmPopup
            modal: true
            focus: true
            anchors.centerIn: Overlay.overlay
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            padding: Theme.spacingXL
            width: 720
            background: Rectangle {
                radius: Theme.cornerRadiusXL
                color: Theme.surfaceContainer
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
            }

            contentItem: ColumnLayout {
                spacing: Theme.spacingM

                RowLayout {
                    spacing: Theme.spacingS
                    DIcon { name: "restore"; size: Theme.iconSizeMedium; color: Theme.primary }
                    StyledText {
                        text: "Restore item?"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "This item will be restored to its original location."
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 680
                    Layout.preferredHeight: 380
                    Layout.maximumWidth: 680
                    Layout.maximumHeight: 380

                    AnimatedImage {
                        id: thumbRestoreAnim
                        anchors.fill: parent
                        source: thumbRestoreConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Restore.webp" : ""
                        playing: thumbRestoreConfirmPopup.visible
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    Rectangle {
                        id: thumbRestoreMask
                        anchors.fill: parent
                        radius: Theme.cornerRadiusL
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: thumbRestoreAnim
                        maskEnabled: true
                        maskSource: thumbRestoreMask
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property real outerR: Style.buttonHeightS / 2
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Style.buttonHeightS
                        topLeftRadius: parent.outerR
                        bottomLeftRadius: parent.outerR
                        topRightRadius: (cancelThumbRestoreMouse.containsMouse || cancelThumbRestoreMouse.pressed) ? parent.outerR : parent.innerR
                        bottomRightRadius: (cancelThumbRestoreMouse.containsMouse || cancelThumbRestoreMouse.pressed) ? parent.outerR : parent.innerR
                        color: cancelThumbRestoreMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.outlineMedium ?? Theme.outlineVariant

                        Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: cancelThumbRestoreMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: thumbRestoreConfirmPopup.close()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Style.buttonHeightS
                        topLeftRadius: (confirmThumbRestoreMouse.containsMouse || confirmThumbRestoreMouse.pressed) ? parent.outerR : parent.innerR
                        bottomLeftRadius: (confirmThumbRestoreMouse.containsMouse || confirmThumbRestoreMouse.pressed) ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR
                        bottomRightRadius: parent.outerR
                        color: confirmThumbRestoreMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                        border.width: 1
                        border.color: Theme.primary

                        Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "restore"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Restore"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: confirmThumbRestoreMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                thumbRestoreConfirmPopup.close();
                                if (root.imageItem)
                                    ImageService.restoreFromTrash(root.imageItem);
                            }
                        }
                    }
                }
            }
        }
    }
}
