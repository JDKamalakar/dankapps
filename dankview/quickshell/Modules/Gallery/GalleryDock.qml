import QtQuick
import QtQuick.Controls
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    readonly property bool isSelectionMode: ImageService.gallerySelectedCount > 0
    readonly property bool isEditAlbumsMode: ImageService.albumsEditMode && ImageService.galleryTab === "albums"
    readonly property bool isDockActive: isSelectionMode || isEditAlbumsMode || ImageService.undoAvailable
    readonly property string dockState: isSelectionMode ? "selection" : (isEditAlbumsMode ? "editAlbums" : (ImageService.undoAvailable ? "undo" : ""))

    readonly property real targetWidth: {
        if (dockState === "selection") return selectionRow.implicitWidth + Style.spacingM * 2;
        if (dockState === "editAlbums") return editAlbumsRow.implicitWidth + Style.spacingS * 2;
        if (dockState === "undo") return undoRow.implicitWidth + Style.spacingM * 2;
        return 0;
    }

    implicitHeight: Style.buttonHeightM
    implicitWidth: dockPill.width
    visible: opacity > 0
    opacity: isDockActive ? 1.0 : 0.0
    scale: isDockActive ? 1.0 : 0.88

    Behavior on opacity {
        DAnim {
            duration: M3E.effectsDefaultMs
            easing.bezierCurve: M3E.curveDefaultEffects
        }
    }
    Behavior on scale {
        DAnim {
            duration: M3E.spatialFastMs
            easing.bezierCurve: M3E.curveFastSpatial
        }
    }

    // Unified M3E Floating Pill Container that morphs across contextual action states
    ElevationShadow {
        anchors.centerIn: dockPill
        width: dockPill.width
        height: dockPill.height
        z: -1
        targetRadius: dockPill.radius
        targetColor: dockPill.color
        level: Style.elevationLevel2
    }

    Rectangle {
        id: dockPill
        anchors.centerIn: parent
        height: Style.buttonHeightM
        width: Math.max(1, root.targetWidth)
        radius: Style.cornerRadiusXL
        color: Style.foregroundColor(Style.surfaceContainerHigh, false)
        border.color: Style.withAlpha(Style.primary, 0.22)
        border.width: 1
        clip: true

        Behavior on width {
            enabled: !Style.reduceMotion && Style.currentAnimationSpeed !== Style.AnimationSpeed.None
            DAnim {
                duration: M3E.spatialDefaultMs
                easing.bezierCurve: M3E.curveDefaultSpatial
            }
        }
        Behavior on border.color {
            DColorAnim {
                duration: M3E.effectsFastMs
                easing.bezierCurve: M3E.curveFastEffects
            }
        }

        // === 2. Edit Albums State (Cancel / Confirm) ===
        // === 3. Undo State (30s Undo / Dismiss) ===
        RowLayout {
            id: undoRow
            anchors.centerIn: parent
            spacing: Style.spacingS
            visible: opacity > 0
            opacity: root.dockState === "undo" ? 1.0 : 0.0
            scale: root.dockState === "undo" ? 1.0 : 0.92

            Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
            Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

            StyledText {
                text: ImageService.undoMessage
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            RowLayout {
                spacing: 4
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                Rectangle {
                    implicitWidth: undoBtnRow.implicitWidth + Theme.spacingM * 2
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (undoMouse.containsMouse || undoMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (undoMouse.containsMouse || undoMouse.pressed) ? parent.outerR : parent.innerR
                    color: undoMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                    border.width: 1
                    border.color: Theme.primary

                    Row {
                        id: undoBtnRow
                        anchors.centerIn: parent
                        spacing: 4
                        DIcon { name: "undo"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Undo"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: undoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ImageService.cancelPendingUndo()
                    }
                }

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (dismissUndoMouse.containsMouse || dismissUndoMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (dismissUndoMouse.containsMouse || dismissUndoMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: dismissUndoMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: Theme.outlineMedium ?? Theme.outlineVariant

                    DIcon { anchors.centerIn: parent; name: "close"; size: 15; color: Theme.surfaceText }
                    MouseArea {
                        id: dismissUndoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ImageService.commitPendingUndo()
                    }
                }
            }
        }

        RowLayout {
            id: editAlbumsRow
            anchors.centerIn: parent
            spacing: 4
            visible: opacity > 0
            opacity: root.dockState === "editAlbums" ? 1.0 : 0.0
            scale: root.dockState === "editAlbums" ? 1.0 : 0.92

            Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
            Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

            readonly property real outerR: Style.buttonHeightS / 2
            readonly property real innerR: Theme.cornerRadiusS ?? 8

            Rectangle {
                implicitWidth: cancelEditRow.implicitWidth + Theme.spacingM * 2
                implicitHeight: Style.buttonHeightS
                topLeftRadius: parent.outerR
                bottomLeftRadius: parent.outerR
                topRightRadius: (cancelEditMouse.containsMouse || cancelEditMouse.pressed) ? parent.outerR : parent.innerR
                bottomRightRadius: (cancelEditMouse.containsMouse || cancelEditMouse.pressed) ? parent.outerR : parent.innerR
                color: cancelEditMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.7) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                border.width: 1
                border.color: cancelEditMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                Row {
                    id: cancelEditRow
                    anchors.centerIn: parent
                    spacing: 4
                    DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                }

                MouseArea {
                    id: cancelEditMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.cancelEditAlbums()
                }
            }

            Rectangle {
                implicitWidth: confirmEditRow.implicitWidth + Theme.spacingM * 2
                implicitHeight: Style.buttonHeightS
                topLeftRadius: (confirmEditMouse.containsMouse || confirmEditMouse.pressed) ? parent.outerR : parent.innerR
                bottomLeftRadius: (confirmEditMouse.containsMouse || confirmEditMouse.pressed) ? parent.outerR : parent.innerR
                topRightRadius: parent.outerR
                bottomRightRadius: parent.outerR
                color: confirmEditMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                border.width: 1
                border.color: Theme.primary

                Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                Row {
                    id: confirmEditRow
                    anchors.centerIn: parent
                    spacing: 4
                    DIcon { name: "check"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: "Confirm"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                }

                MouseArea {
                    id: confirmEditMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.confirmEditAlbums()
                }
            }
        }

        // === 3. Selection Toolbar State ===
        RowLayout {
            id: selectionRow
            anchors.centerIn: parent
            spacing: Style.spacingS
            visible: opacity > 0
            opacity: root.dockState === "selection" ? 1.0 : 0.0
            scale: root.dockState === "selection" ? 1.0 : 0.92

            Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
            Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

            // Leading count chip — M3E tonal chip
            Rectangle {
                id: countChip
                implicitHeight: Style.buttonHeightXS
                implicitWidth: countRow.implicitWidth + Style.spacingM * 2
                radius: Style.fullRadius(height, height)
                color: Style.primaryContainer

                RowLayout {
                    id: countRow
                    anchors.centerIn: parent
                    spacing: Style.spacingXS

                    DIcon {
                        name: "check_circle"
                        size: Style.chipIconSize
                        color: Style.onPrimaryContainer
                    }
                    StyledText {
                        text: ImageService.gallerySelectedCount + " selected"
                        font.pixelSize: Style.fontSizeSmall
                        font.weight: Style.fontWeightMedium
                        color: Style.onPrimaryContainer
                    }
                    DIcon {
                        name: "close"
                        size: Style.iconSizeSmall
                        color: Style.onPrimaryContainer
                        opacity: 0.85
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.clearSelection()
                }
            }

            // Divider
            Rectangle {
                implicitWidth: Style.dividerWidth
                implicitHeight: Style.iconSize
                color: Style.outlineVariant
                opacity: 0.30
            }

            // Action group 1 (Segmented)
            RowLayout {
                spacing: 4
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (selAllMouse.containsMouse || selAllMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (selAllMouse.containsMouse || selAllMouse.pressed) ? parent.outerR : parent.innerR
                    color: (ImageService.isAllSelected || selAllMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: ImageService.isAllSelected ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon {
                        anchors.centerIn: parent
                        name: ImageService.isAllSelected ? "deselect" : "select_all"
                        size: 16
                        color: ImageService.isAllSelected ? Theme.primary : Theme.surfaceText
                    }

                    DTooltipHost {
                        anchors.fill: parent
                        z: 2
                        text: ImageService.isAllSelected ? "Deselect All (Ctrl+A)" : "Select All (Ctrl+A)"
                    }

                    MouseArea {
                        id: selAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ImageService.selectAll()
                    }
                }

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (favSelMouse.containsMouse || favSelMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (favSelMouse.containsMouse || favSelMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: favSelMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: favSelMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon {
                        anchors.centerIn: parent
                        name: ImageService.galleryTab === "trash" ? "restore" : "favorite"
                        size: 16
                        color: Theme.surfaceText
                    }

                    DTooltipHost {
                        anchors.fill: parent
                        z: 2
                        text: ImageService.galleryTab === "trash" ? "Restore Selected" : "Favorite Selected"
                    }

                    MouseArea {
                        id: favSelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (ImageService.galleryTab === "trash") {
                                restoreConfirmPopup.open();
                            } else {
                                ImageService.toggleFavoriteSelected();
                            }
                        }
                    }
                }
            }

            // Divider between groups
            Rectangle {
                implicitWidth: Style.dividerWidth
                implicitHeight: Style.iconSize
                color: Style.outlineVariant
                opacity: 0.20
            }

            // Action group 2 (Segmented, hidden in Trash)
            RowLayout {
                visible: ImageService.galleryTab !== "trash"
                spacing: 4
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (copySelMouse.containsMouse || copySelMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (copySelMouse.containsMouse || copySelMouse.pressed) ? parent.outerR : parent.innerR
                    color: copySelMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: copySelMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon { anchors.centerIn: parent; name: "content_copy"; size: 16; color: Theme.surfaceText }
                    DTooltipHost {
                        anchors.fill: parent
                        z: 2
                        text: "Copy to Clipboard (Ctrl+C)"
                    }

                    MouseArea {
                        id: copySelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ImageService.copySelectedFiles()
                    }
                }

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    radius: (openSelMouse.containsMouse || openSelMouse.pressed) ? parent.outerR : parent.innerR
                    color: openSelMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: openSelMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on radius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon { anchors.centerIn: parent; name: "open_in_new"; size: 16; color: Theme.surfaceText }
                    MouseArea {
                        id: openSelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const list = ImageService.gallerySelectedList;
                            if (list && list.length > 0) {
                                ImageService.openImageFromGallery(list[0], "", list);
                            }
                        }
                    }
                    DTooltipHost {
                        anchors.fill: parent
                        z: 2
                        text: "Open Selected"
                    }
                }

                Rectangle {
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (openWithSelMouse.containsMouse || openWithSelMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (openWithSelMouse.containsMouse || openWithSelMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: openWithSelMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: openWithSelMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon { anchors.centerIn: parent; name: "apps"; size: 16; color: Theme.surfaceText }
                    MouseArea {
                        id: openWithSelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ImageService.openWithDialog(ImageService.gallerySelectedList)
                    }
                    DTooltipHost {
                        anchors.fill: parent
                        z: 2
                        text: "Open With"
                    }
                }
            }

            Rectangle {
                implicitWidth: Style.dividerWidth
                implicitHeight: Style.iconSize
                color: Style.outlineVariant
                opacity: 0.20
            }

            // Destructive pill button
            Rectangle {
                implicitWidth: delRow.implicitWidth + Theme.spacingM * 2
                implicitHeight: Style.buttonHeightXS
                radius: height / 2
                color: delSelMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
                border.width: 1
                border.color: delSelMouse.containsMouse ? Theme.error : Theme.withAlpha(Theme.error, 0.5)

                Row {
                    id: delRow
                    anchors.centerIn: parent
                    spacing: 4
                    DIcon {
                        name: ImageService.galleryTab === "trash" ? "delete_forever" : "delete"
                        size: 16
                        color: Theme.error
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: ImageService.galleryTab === "trash" ? "Delete" : "Trash"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.error
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: delSelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (ImageService.galleryTab === "trash") {
                            deleteConfirmPopup.open();
                        } else {
                            ImageService.trashSelected();
                        }
                    }
                }
                DTooltipHost {
                    anchors.fill: parent
                    z: 2
                    text: ImageService.galleryTab === "trash" ? "Delete Permanently" : "Move to Trash (Delete)"
                }
            }
        }
    }

    Popup {
        id: deleteConfirmPopup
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
                text: "Selected items will be permanently deleted and cannot be recovered."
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
                    id: dockDelAnim
                    anchors.fill: parent
                    source: deleteConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Delete_Permanantly.webp" : ""
                    playing: deleteConfirmPopup.visible
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                Rectangle {
                    id: dockDelMask
                    anchors.fill: parent
                    radius: Theme.cornerRadiusL
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: dockDelAnim
                    maskEnabled: true
                    maskSource: dockDelMask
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
                    topRightRadius: (cancelDelMouse.containsMouse || cancelDelMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelDelMouse.containsMouse || cancelDelMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelDelMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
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
                        id: cancelDelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: deleteConfirmPopup.close()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Style.buttonHeightS
                    topLeftRadius: (confirmDelMouse.containsMouse || confirmDelMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (confirmDelMouse.containsMouse || confirmDelMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: confirmDelMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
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
                        id: confirmDelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            deleteConfirmPopup.close();
                            ImageService.scheduleUndoable("Deleted permanently", () => ImageService.deletePermanentlySelectedFromTrash());
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: restoreConfirmPopup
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
                    text: "Restore items?"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightBold
                    color: Theme.surfaceText
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "Selected items will be restored to their original location."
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
                    id: dockRestoreAnim
                    anchors.fill: parent
                    source: restoreConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Restore.webp" : ""
                    playing: restoreConfirmPopup.visible
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                Rectangle {
                    id: dockRestoreMask
                    anchors.fill: parent
                    radius: Theme.cornerRadiusL
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: dockRestoreAnim
                    maskEnabled: true
                    maskSource: dockRestoreMask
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
                    topRightRadius: (cancelRestoreMouse.containsMouse || cancelRestoreMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelRestoreMouse.containsMouse || cancelRestoreMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelRestoreMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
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
                        id: cancelRestoreMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: restoreConfirmPopup.close()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Style.buttonHeightS
                    topLeftRadius: (confirmRestoreMouse.containsMouse || confirmRestoreMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (confirmRestoreMouse.containsMouse || confirmRestoreMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: confirmRestoreMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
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
                        id: confirmRestoreMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            restoreConfirmPopup.close();
                            ImageService.restoreSelectedFromTrash();
                        }
                    }
                }
            }
        }
    }
}
