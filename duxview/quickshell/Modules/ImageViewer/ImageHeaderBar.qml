import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    required property var windowControls
    readonly property bool isHandleLayout: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle"
    readonly property real handleTopInset: (isHandleLayout && !ImageService.galleryMode) ? 16 : 0
    implicitHeight: (ImageService.galleryMode ? header.implicitHeight : Math.max(header.implicitHeight, leadingRow.implicitHeight + header.verticalPadding + header.bottomPadding)) + handleTopInset

    signal closeRequested
    signal deleteRequested
    signal restoreRequested
    signal permanentDeleteRequested

    DWindowHeader {
        id: header
        anchors.fill: parent
        anchors.topMargin: root.handleTopInset
        verticalPadding: root.isHandleLayout ? 4 : Style.windowChromeInset
        bottomPadding: root.isHandleLayout ? 10 : Style.windowChromeInset
        controls: root.windowControls
        showWindowButtons: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated"
        title: ImageService.galleryMode ? "Gallery" : (ImageService.currentFileName || "DUX Gallery")
        onCloseRequested: root.closeRequested()
    }

    // Leading item: Back to Gallery button / App icon
    RowLayout {
        id: leadingRow
        anchors.left: parent.left
        anchors.leftMargin: header.edgeInset
        y: root.handleTopInset + header.verticalPadding + Math.max(0, (Style.windowButtonSize - height) / 2)
        spacing: Style.spacingS

        Rectangle {
            visible: !ImageService.galleryMode
            implicitWidth: backRow.implicitWidth + Theme.spacingM * 2
            implicitHeight: Style.buttonHeightXS
            readonly property bool isHovered: backHover.hovered || backMouse.containsMouse
            radius: (isHovered || backMouse.pressed) ? height / 2 : 6
            color: isHovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1
            border.color: isHovered ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: backMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Row {
                id: backRow
                anchors.centerIn: parent
                spacing: Style.spacingXS
                DIcon { name: "arrow_back"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Back"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
            }

            HoverHandler {
                id: backHover
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ImageService.backToGallery()
            }
        }
    }

    // Trailing item: Favorite & Info grouped buttons
    RowLayout {
        id: trailingRow
        visible: !ImageService.galleryMode && ImageService.currentFilePath !== "" && !ImageService.inspectorOpen
        anchors.right: parent.right
        anchors.rightMargin: Math.max(header.buttonsReserve, header.edgeInset)
        y: root.handleTopInset + header.verticalPadding + Math.max(0, (Style.windowButtonSize - height) / 2)
        spacing: 4
        readonly property real outerR: Style.buttonHeightXS / 2
        readonly property real innerR: 6

        Rectangle {
            id: favBtn
            readonly property bool isFav: ImageService.isFavorite(ImageService.currentFilePath)
            readonly property bool isHovered: favHover.hovered || favMouse.containsMouse
            implicitWidth: Style.buttonHeightXS
            implicitHeight: Style.buttonHeightXS
            topLeftRadius: trailingRow.outerR
            bottomLeftRadius: trailingRow.outerR
            topRightRadius: (isFav || isHovered || favMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            bottomRightRadius: (isFav || isHovered || favMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            color: isFav ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18) : (isHovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest)
            border.width: 1
            border.color: isFav ? Theme.error : (isHovered ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))
            scale: favMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

            Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            DIcon {
                anchors.centerIn: parent
                name: parent.isFav ? "favorite" : "favorite_border"
                filled: parent.isFav
                size: 16
                color: parent.isFav ? Theme.error : Theme.surfaceText
            }

            HoverHandler {
                id: favHover
            }

            MouseArea {
                id: favMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ImageService.toggleFavorite(ImageService.currentFilePath)
            }

            DTooltipHost {
                target: favBtn
                hoverArea: favMouse
                text: favBtn.isFav ? "Remove from Favorites (F)" : "Add to Favorites (F)"
                side: "bottom"
            }
        }

        // Restore button (only when viewing trashed media)
        Rectangle {
            id: restoreBtn
            readonly property bool isTrashed: ImageService.galleryTab === "trash" || ImageService.currentFilePath.indexOf("/Trash/files/") !== -1
            visible: isTrashed
            readonly property bool isHovered: restoreHover.hovered || restoreMouse.containsMouse
            implicitWidth: Style.buttonHeightXS
            implicitHeight: Style.buttonHeightXS
            radius: (isHovered || restoreMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            color: isHovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1
            border.color: isHovered ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: restoreMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            DIcon { anchors.centerIn: parent; name: "restore"; size: 16; color: parent.isHovered ? Theme.primary : Theme.surfaceText }
            HoverHandler { id: restoreHover }
            MouseArea { id: restoreMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.restoreRequested() }
            DTooltipHost { target: restoreBtn; hoverArea: restoreMouse; text: "Restore from Trash"; side: "bottom" }
        }

        // Middle: Trash / Permanent Delete button (context-aware)
        Rectangle {
            id: trashBtn
            readonly property bool isTrashed: ImageService.galleryTab === "trash" || ImageService.currentFilePath.indexOf("/Trash/files/") !== -1
            readonly property bool isHovered: trashHover.hovered || trashMouse.containsMouse
            implicitWidth: Style.buttonHeightXS
            implicitHeight: Style.buttonHeightXS
            radius: (isHovered || trashMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            color: isHovered ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.18) : Theme.surfaceContainerHighest
            border.width: 1
            border.color: isHovered ? Theme.error : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: trashMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            DIcon {
                anchors.centerIn: parent
                name: parent.isTrashed ? "delete_forever" : "delete"
                size: 16
                color: parent.isHovered ? Theme.error : Theme.surfaceText
            }

            HoverHandler {
                id: trashHover
            }

            MouseArea {
                id: trashMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (trashBtn.isTrashed) {
                        root.permanentDeleteRequested();
                    } else {
                        root.deleteRequested();
                    }
                }
            }

            DTooltipHost {
                target: trashBtn
                hoverArea: trashMouse
                text: trashBtn.isTrashed ? "Delete Permanently (Del)" : "Move to Trash (Del)"
                side: "bottom"
            }
        }

        Rectangle {
            readonly property bool isHovered: infoHover.hovered || infoMouse.containsMouse
            implicitWidth: Style.buttonHeightXS
            implicitHeight: Style.buttonHeightXS
            topLeftRadius: (ImageService.inspectorOpen || isHovered || infoMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            bottomLeftRadius: (ImageService.inspectorOpen || isHovered || infoMouse.pressed) ? trailingRow.outerR : trailingRow.innerR
            topRightRadius: trailingRow.outerR
            bottomRightRadius: trailingRow.outerR
            color: ImageService.inspectorOpen ? Theme.withAlpha(Theme.primary, 0.22) : (isHovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest)
            border.width: 1
            border.color: (ImageService.inspectorOpen || isHovered) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: infoMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

            Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            DIcon {
                anchors.centerIn: parent
                name: "info"
                filled: ImageService.inspectorOpen
                size: 16
                color: ImageService.inspectorOpen ? Theme.primary : Theme.surfaceText
            }

            HoverHandler {
                id: infoHover
            }

            MouseArea {
                id: infoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ImageService.toggleInspector()
            }
        }
    }
}
