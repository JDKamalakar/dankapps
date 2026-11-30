import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.DCommon.FileBrowser
import "."
import "../Gallery"

FloatingWindow {
    id: window

    title: ImageService.galleryMode ? "Gallery — DUX Galary" : (ImageService.currentFileName ? (ImageService.currentFileName + " — DUX Galary") : "DUX Galary")
    minimumSize: Qt.size(480, 360)
    implicitWidth: 1050
    implicitHeight: 720
    color: Theme.windowSurface
    surfaceFormat.opaque: false
    visible: true

    Item {
        id: rootContent
        anchors.fill: parent
        focus: true

        Connections {
            target: ImageService
            function onGalleryModeChanged() {
                if (!ImageService.galleryMode)
                    rootContent.forceActiveFocus()
            }
        }

        // Keyboard navigation and shortcuts
        Keys.onPressed: event => {
            switch (event.key) {
            // Navigation
            case Qt.Key_Left:
            case Qt.Key_PageUp:
            case Qt.Key_Backspace:
                ImageService.prevImage();
                event.accepted = true;
                break;
            case Qt.Key_Right:
            case Qt.Key_PageDown:
                ImageService.nextImage();
                event.accepted = true;
                break;
            case Qt.Key_Space:
                if (ImageService.isAnimated && !ImageService.galleryMode) {
                    ImageService.togglePlayback();
                } else {
                    ImageService.nextImage();
                }
                event.accepted = true;
                break;

            // Zoom & Scale
            case Qt.Key_Plus:
            case Qt.Key_Equal:
                ImageService.zoomIn();
                event.accepted = true;
                break;
            case Qt.Key_Minus:
                ImageService.zoomOut();
                event.accepted = true;
                break;
            case Qt.Key_0:
                ImageService.fitToWindow();
                event.accepted = true;
                break;
            case Qt.Key_1:
                ImageService.actualSize();
                event.accepted = true;
                break;

            // Rotation & Orientation
            case Qt.Key_R:
                if (event.modifiers & Qt.ShiftModifier) {
                    ImageService.rotateCounterClockwise();
                } else {
                    ImageService.rotateClockwise();
                }
                event.accepted = true;
                break;
            case Qt.Key_L:
                ImageService.rotateCounterClockwise();
                event.accepted = true;
                break;
            case Qt.Key_H:
            case Qt.Key_M:
                ImageService.toggleFlipHorizontal();
                event.accepted = true;
                break;
            case Qt.Key_V:
                ImageService.toggleFlipVertical();
                event.accepted = true;
                break;

            // Actions & Editing
            case Qt.Key_A:
                if (event.modifiers & Qt.ControlModifier) {
                    if (ImageService.galleryMode) {
                        ImageService.selectAll();
                        event.accepted = true;
                    }
                } else if (!ImageService.galleryMode && ImageService.currentFilePath !== "") {
                    ImageService.annotateImage();
                    event.accepted = true;
                }
                break;
            case Qt.Key_C:
                if (ImageService.galleryMode && ImageService.gallerySelectedCount > 0) {
                    ImageService.copySelectedFiles();
                } else {
                    ImageService.copyToClipboard();
                }
                event.accepted = true;
                break;
            case Qt.Key_X:
                ImageService.toggleCropMode();
                event.accepted = true;
                break;
            case Qt.Key_E:
                ImageService.toggleEditMode();
                event.accepted = true;
                break;
            case Qt.Key_S:
                saveDialog.cropRegion = null;
                ImageService.openSaveDialog();
                event.accepted = true;
                break;
            case Qt.Key_P:
                ImageService.printImage();
                event.accepted = true;
                break;
            case Qt.Key_W:
                ImageService.setAsWallpaper();
                event.accepted = true;
                break;

            // File & Trash Management
            case Qt.Key_O:
                ImageService.openFileDialog();
                event.accepted = true;
                break;
            case Qt.Key_Delete:
            case Qt.Key_D:
                if (ImageService.galleryMode && ImageService.gallerySelectedCount > 0) {
                    ImageService.trashSelected();
                } else {
                    ImageService.moveToTrash();
                }
                event.accepted = true;
                break;
            case Qt.Key_Z:
                if (event.modifiers & Qt.ControlModifier) {
                    if (event.modifiers & Qt.ShiftModifier) {
                        ImageService.redoTransform();
                    } else {
                        ImageService.undoTransform();
                    }
                } else {
                    ImageService.undoTrash();
                }
                event.accepted = true;
                break;
            case Qt.Key_Y:
                if (event.modifiers & Qt.ControlModifier) {
                    ImageService.redoTransform();
                    event.accepted = true;
                }
                break;
            case Qt.Key_U:
                ImageService.undoTrash();
                event.accepted = true;
                break;

            case Qt.Key_F:
                if (event.modifiers & Qt.ControlModifier) {
                    windowControls.tryToggleMaximize();
                } else if (!ImageService.galleryMode && ImageService.currentFilePath !== "") {
                    ImageService.toggleFavorite(ImageService.currentFilePath);
                } else {
                    windowControls.tryToggleMaximize();
                }
                event.accepted = true;
                break;
            case Qt.Key_F11:
                windowControls.tryToggleMaximize();
                event.accepted = true;
                break;
            case Qt.Key_I:
                ImageService.toggleInspector();
                event.accepted = true;
                break;
            case Qt.Key_K:
            case Qt.Key_Tab:
                ImageService.toggleLockUI();
                event.accepted = true;
                break;

            // Modal & Dialog Keys
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (ImageService.cropMode && !cropOverlay.promptVisible) {
                    cropOverlay.applyCrop();
                    event.accepted = true;
                } else if (ImageService.editMode) {
                    ImageService.editMode = false;
                    event.accepted = true;
                }
                break;
            case Qt.Key_Escape:
                if (ImageService.galleryMode && galleryView.filterSortDialogOpen) {
                    galleryView.closeFilterSortDialog();
                    event.accepted = true;
                } else if (ImageService.galleryMode && ImageService.gallerySelectedCount > 0) {
                    ImageService.clearSelection();
                    event.accepted = true;
                } else if (ImageService.uiLocked) {
                    ImageService.uiLocked = false;
                    event.accepted = true;
                } else if (cropOverlay.promptVisible) {
                    cropOverlay.promptVisible = false;
                    event.accepted = true;
                } else if (ImageService.cropMode) {
                    ImageService.cropMode = false;
                    event.accepted = true;
                } else if (ImageService.editMode) {
                    ImageService.editMode = false;
                    event.accepted = true;
                } else if (ImageService.saveMode) {
                    ImageService.saveMode = false;
                    saveDialog.cropRegion = null;
                    event.accepted = true;
                } else if (ImageService.inspectorOpen) {
                    ImageService.inspectorOpen = false;
                    event.accepted = true;
                } else if (!ImageService.galleryMode) {
                    ImageService.backToGallery();
                    event.accepted = true;
                } else if (window.maximized) {
                    windowControls.tryToggleMaximize();
                    event.accepted = true;
                } else {
                    event.accepted = true;
                }
                break;
            }
        }

        // Floating Window Controls (resizing, moving, maximizing)
        
    WindowBlur {
        targetWindow: window
        blurEnabled: Theme.translucentWindows
        blurWidth: window.width
        blurHeight: window.height
    }

    FloatingWindowControls {
            id: windowControls
            targetWindow: window
        }

        // Window background card with border outline
        Rectangle {
            id: windowFrame
            anchors.fill: parent
            radius: window.maximized ? 0 : Theme.windowRadius
            color: Theme.windowSurface
            border.color: M3E.stroke(Theme.outlineVariant, M3E.strokePopup)
            border.width: window.maximized ? 0 : 1
            clip: !window.maximized

            // Top hover zone to reveal auto-hidden header (below headerBarBg so header buttons stay on top)
            Item {
                id: headerHoverZone
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.max(headerBar.implicitHeight, 48)
                z: 39

                HoverHandler {
                    id: headerHover
                    onHoveredChanged: {
                        if (hovered || headerBarHover.hovered) {
                            headerBarBg.headerAutoHidden = false;
                            headerHideTimer.stop();
                        } else if (!ImageService.galleryMode) {
                            headerHideTimer.restart();
                        }
                    }
                }
            }

            Timer {
                id: headerHideTimer
                interval: 1200
                repeat: false
                running: !ImageService.galleryMode && !headerHover.hovered && !headerBarHover.hovered && !headerBarBg.headerAutoHidden
                onTriggered: headerBarBg.headerAutoHidden = true
            }

            Connections {
                target: ImageService
                function onCurrentFilePathChanged() {
                    if (!ImageService.galleryMode) {
                        headerBarBg.headerAutoHidden = false;
                        headerHideTimer.restart();
                    }
                }
                function onGalleryModeChanged() {
                    headerBarBg.headerAutoHidden = false;
                    if (!ImageService.galleryMode) {
                        headerHideTimer.restart();
                    } else {
                        headerHideTimer.stop();
                    }
                }
            }

            // Top Header Bar — thin DankWindowHeader with centered title, expand & close
            Rectangle {
                id: headerBarBg
                property bool headerAutoHidden: false
                readonly property bool headerVisible: !ImageService.uiLocked && (ImageService.galleryMode || !headerAutoHidden || headerHover.hovered || headerBarHover.hovered)
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: headerBar.implicitHeight
                bottomLeftRadius: ImageService.galleryMode ? 0 : Theme.cornerRadiusL
                bottomRightRadius: ImageService.galleryMode ? 0 : Theme.cornerRadiusL
                color: ImageService.galleryMode ? "transparent" : Theme.withAlpha(Theme.cardSurface, 0.90)
                border.color: ImageService.galleryMode ? "transparent" : Theme.withAlpha(Theme.outlineVariant, 0.25)
                border.width: ImageService.galleryMode ? 0 : 1
                opacity: headerVisible ? 1.0 : 0.0
                visible: opacity > 0
                z: 40

                HoverHandler {
                    id: headerBarHover
                    onHoveredChanged: {
                        if (hovered) {
                            headerBarBg.headerAutoHidden = false;
                            headerHideTimer.stop();
                        } else if (!ImageService.galleryMode && !headerHover.hovered) {
                            headerHideTimer.restart();
                        }
                    }
                }

                transform: Translate {
                    y: headerBarBg.headerVisible ? 0 : -headerBarBg.height
                    Behavior on y { DAnim { duration: 350; easing.bezierCurve: M3E.curveFastSpatial } }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 350
                        easing.type: Theme.standardEasing
                    }
                }

                ImageHeaderBar {
                    id: headerBar
                    windowControls: windowControls
                    anchors.fill: parent
                    onCloseRequested: Qt.quit()
                }
            }

            // Gallery View (Shown when dankview opens without an image or when returned to gallery)
            GalleryView {
                id: galleryView
                windowControls: windowControls
                targetWindow: window
                anchors.top: headerBarBg.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                opacity: ImageService.galleryMode ? 1.0 : 0.0
                visible: opacity > 0
                z: 35

                Behavior on opacity {
                    DAnim {
                        duration: Theme.mediumDuration
                        easing.bezierCurve: Theme.expressiveCurves.standard
                    }
                }
            }

            // Main Image Canvas Container (Edge-to-edge Viewport)
            Rectangle {
                id: canvasContainer
                anchors.fill: parent
                radius: SettingsData.viewerRoundedCorners ? Theme.cornerRadiusL : 0
                color: SettingsData.viewerBackgroundMode === "black" ? "#000000" : (SettingsData.viewerBackgroundMode === "white" ? "#ffffff" : Theme.surface)
                clip: true
                opacity: !ImageService.galleryMode ? 1.0 : 0.0
                scale: !ImageService.galleryMode ? 1.0 : 0.86
                visible: opacity > 0

                Behavior on opacity {
                    DAnim {
                        duration: Theme.mediumDuration
                        easing.bezierCurve: Theme.expressiveCurves.emphasizedDecel
                    }
                }
                Behavior on scale {
                    DAnim {
                        duration: Theme.mediumDuration
                        easing.bezierCurve: Theme.expressiveCurves.emphasizedDecel
                    }
                }

                ImageCanvas {
                    id: canvas
                    anchors.fill: parent
                    topInset: ImageService.uiLocked
                        ? Style.spacingM
                        : (headerBarBg.height > 0 ? headerBarBg.height : 40) + Style.spacingM
                    bottomInset: (editFab.height > 0 ? editFab.height : Style.buttonHeightM) + editFab.anchors.bottomMargin + Style.spacingM
                    minBottomInset: Style.spacingM
                    safeCenterWidth: {
                        if (ImageService.uiLocked) return width;
                        const leftClearance = zoomFab.anchors.leftMargin + 128 + Style.spacingM;
                        const rightClearance = editFab.anchors.rightMargin + editFab.width
                            + floatingActionsPill.anchors.rightMargin + floatingActionsPill.implicitWidth + Style.spacingM;
                        const halfWidth = width / 2 - Math.max(leftClearance, rightClearance);
                        return Math.max(0, halfWidth * 2);
                    }
                    sideInset: Style.spacingXL
                }

                // Crop Overlay inside canvas container
                CropOverlay {
                    id: cropOverlay
                    anchors.fill: parent
                    visible: ImageService.cropMode
                    imageX: {
                        if (!visible) return 0;
                        return (parent.width - imageW) / 2 + ImageService.panX;
                    }
                    imageY: {
                        if (!visible) return 0;
                        return (parent.height + canvas.topInset - canvas.effectiveBottomInset - imageH) / 2 + ImageService.panY;
                    }
                    imageW: {
                        if (!visible) return 1;
                        const m = ImageService.currentMeta;
                        return m.width > 0 ? m.width * ImageService.fitScale * ImageService.zoom : 1;
                    }
                    imageH: {
                        if (!visible) return 1;
                        const m = ImageService.currentMeta;
                        return m.height > 0 ? m.height * ImageService.fitScale * ImageService.zoom : 1;
                    }
                    srcW: ImageService.currentMeta.width || 1
                    srcH: ImageService.currentMeta.height || 1

                    onCropped: (x, y, w, h) => ImageService.executeCrop(x, y, w, h)
                    onSaveCopyRequested: (x, y, w, h, shape, radius) => ImageService.saveCropCopy(x, y, w, h, shape, radius)
                    onCopyRequested: (x, y, w, h) => ImageService.copyCropToClipboard(x, y, w, h)
                    onSaveAsRequested: (x, y, w, h) => {
                        ImageService.cropMode = false;
                        saveDialog.cropRegion = { x: x, y: y, w: w, h: h };
                        saveDialog.customDestPath = "";
                        ImageService.saveMode = true;
                    }
                    onCancelled: ImageService.cropMode = false
                }
            }



            // Floating Lock Badge (shown only when UI is locked and hovered nearby)
            Item {
                id: lockBadgeArea
                anchors.top: parent.top
                anchors.right: parent.right
                width: 76
                height: 76
                z: 90
                visible: ImageService.uiLocked

                Rectangle {
                    id: floatingLockBadge
                    anchors.centerIn: parent
                    width: Style.buttonHeightS
                    height: Style.buttonHeightS
                    radius: height / 2
                    color: lockBadgeMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    opacity: lockBadgeMouse.containsMouse ? 0.95 : 0.0
                    border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeCard)
                    border.width: Style.outlineWidth

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.shortDuration
                            easing.type: Theme.standardEasing
                        }
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: "lock_open"
                        size: Style.iconSizeMedium
                        color: Theme.primary
                    }
                }

                MouseArea {
                    id: lockBadgeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ImageService.toggleLockUI();
                    }
                }
            }

            // Dismiss edit bar when clicking outside it (if no sub-mode is active)
            MouseArea {
                anchors.fill: parent
                enabled: ImageService.editMode && !ImageService.cropMode && !ImageService.saveMode
                z: 59
                onClicked: ImageService.editMode = false
            }

            // Edit Toolbar (Right-hand Slider Panel or Horizontal Crop Bar at bottom)
            ImageEditBar {
                id: editBar
                cropOverlay: cropOverlay
                anchors.right: ImageService.cropMode ? undefined : parent.right
                anchors.rightMargin: ImageService.cropMode ? 0 : Style.spacingM
                anchors.horizontalCenter: ImageService.cropMode ? parent.horizontalCenter : undefined
                anchors.bottom: parent.bottom
                anchors.bottomMargin: ImageService.cropMode ? Style.spacingXL : Style.spacingM
                z: 60
            }

            // Edit Pill Button (bottom-right, matches History pill style)
            DButton {
                id: editFab
                anchors.right: parent.right
                anchors.rightMargin: 28
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                iconName: "edit"
                text: "Edit"
                shape: "square"
                buttonHeight: Style.buttonHeightS
                backgroundColor: Theme.surfaceContainerHighest
                textColor: Theme.surfaceText
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
                z: 60

                readonly property bool shouldShow: !ImageService.galleryMode &&
                                                   !ImageService.uiLocked &&
                                                   ImageService.currentFilePath !== "" &&
                                                   !ImageService.editMode &&
                                                   !ImageService.cropMode &&
                                                   !ImageService.saveMode &&
                                                   !ImageService.inspectorOpen
                readonly property bool isDimmed: ImageService.zoom > 1.05 && !hovered

                visible: opacity > 0
                opacity: shouldShow ? (isDimmed ? 0.35 : 1.0) : 0.0
                scale: shouldShow ? 1.0 : 0.8
                tooltipText: "Edit (E)"
                tooltipSide: "left"
                onClicked: ImageService.toggleEditMode()

                Behavior on opacity { DAnim { duration: M3E.effectsMs; easing.bezierCurve: M3E.curveEffects } }
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            }

            // Material 3 Expressive Floating Actions Pill (Connected Button Group)
            Rectangle {
                id: floatingActionsPill
                anchors.right: editFab.left
                anchors.rightMargin: Style.spacingM
                anchors.verticalCenter: editFab.verticalCenter
                implicitHeight: Style.buttonHeightM
                implicitWidth: actionRow.implicitWidth + Style.spacingL
                radius: height / 2
                z: 60

                readonly property bool shouldShow: ImageService.isAnimated &&
                                                   !ImageService.galleryMode &&
                                                   !ImageService.uiLocked &&
                                                   ImageService.currentFilePath !== "" &&
                                                   !ImageService.cropMode &&
                                                   !ImageService.saveMode &&
                                                   !ImageService.inspectorOpen
                readonly property bool isDimmed: ImageService.zoom > 1.05 && !pillHover.hovered

                visible: opacity > 0
                opacity: shouldShow ? (isDimmed ? 0.35 : 1.0) : 0.0
                scale: shouldShow ? 1.0 : 0.8
                color: Theme.withAlpha(Theme.chipSurface, 0.95)
                border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeCard)
                border.width: Style.outlineWidth

                Behavior on opacity { DAnim { duration: M3E.effectsMs; easing.bezierCurve: M3E.curveEffects } }
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                HoverHandler {
                    id: pillHover
                }

                component ConnectedPillButton: DActionButton {
                    property int segIndex: 0
                    property int segCount: 2
                    property bool segActive: false
                    readonly property real pillR: height / 2
                    readonly property real leftR: M3E.leftRadius(segIndex, segCount, pillR, pressed, hovered, segActive, M3E.pressRadiusS)
                    readonly property real rightR: M3E.rightRadius(segIndex, segCount, pillR, pressed, hovered, segActive, M3E.pressRadiusS)

                    buttonSize: Style.buttonHeightS
                    iconSize: Style.iconSizeMedium
                    topLeftRadius: leftR
                    bottomLeftRadius: leftR
                    topRightRadius: rightR
                    bottomRightRadius: rightR
                    backgroundColor: segActive ? Theme.secondaryContainer : (hovered ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                }

                RowLayout {
                    id: actionRow
                    anchors.centerIn: parent
                    spacing: M3E.groupGap

                    readonly property int totalCount: 1

                    ConnectedPillButton {
                        visible: ImageService.isAnimated
                        segIndex: 0
                        segCount: actionRow.totalCount
                        segActive: !ImageService.isPlaying
                        iconName: ImageService.isPlaying ? "pause" : "play_arrow"
                        iconColor: !ImageService.isPlaying ? Theme.primary : Theme.surfaceText
                        tooltipText: ImageService.isPlaying ? "Pause GIF (Space)" : "Play GIF (Space)"
                        tooltipSide: "top"
                        onClicked: ImageService.togglePlayback()
                    }
                }
            }

            // Grouped Zoom controls (-, Zoom %, +)
            Item {
                id: zoomFab
                anchors.left: parent.left
                anchors.leftMargin: 28
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                implicitWidth: zoomContentRow.implicitWidth
                implicitHeight: Style.buttonHeightXS
                z: 60

                readonly property bool shouldShow: !ImageService.galleryMode &&
                                                   !ImageService.uiLocked &&
                                                   ImageService.currentFilePath !== "" &&
                                                   !ImageService.editMode &&
                                                   !ImageService.cropMode &&
                                                   !ImageService.saveMode &&
                                                   !ImageService.inspectorOpen
                readonly property bool isDimmed: ImageService.zoom > 1.05 && !zoomHover.hovered

                visible: opacity > 0
                opacity: shouldShow ? (isDimmed ? 0.35 : 1.0) : 0.0
                scale: shouldShow ? 1.0 : 0.8

                Behavior on opacity { DAnim { duration: M3E.effectsMs; easing.bezierCurve: M3E.curveEffects } }
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                HoverHandler {
                    id: zoomHover
                }

                RowLayout {
                    id: zoomContentRow
                    anchors.centerIn: parent
                    spacing: zoomHover.hovered ? 4 : 0
                    readonly property real outerR: zoomFab.height / 2
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Behavior on spacing { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                    // "-" button (shown when hovered)
                    Rectangle {
                        implicitWidth: zoomHover.hovered ? Style.buttonHeightXS : 0
                        implicitHeight: Style.buttonHeightXS
                        opacity: zoomHover.hovered ? 1.0 : 0.0
                        visible: opacity > 0
                        clip: true
                        Behavior on implicitWidth { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                        topLeftRadius: zoomContentRow.outerR
                        bottomLeftRadius: zoomContentRow.outerR
                        topRightRadius: zoomOutMouse.containsMouse ? zoomContentRow.outerR : zoomContentRow.innerR
                        bottomRightRadius: zoomOutMouse.containsMouse ? zoomContentRow.outerR : zoomContentRow.innerR
                        color: zoomOutMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                        border.width: 1
                        border.color: zoomOutMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                        DIcon { anchors.centerIn: parent; name: "remove"; size: 16; color: Theme.surfaceText }
                        MouseArea {
                            id: zoomOutMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ImageService.zoomOut()
                        }
                    }

                    // Center Zoom % button
                    Rectangle {
                        id: zoomCenterBtn
                        implicitWidth: zoomCenterRow.implicitWidth + Theme.spacingM * 2
                        implicitHeight: Style.buttonHeightXS
                        radius: zoomHover.hovered ? (zoomResetMouse.containsMouse ? zoomContentRow.outerR : zoomContentRow.innerR) : zoomContentRow.outerR
                        color: zoomResetMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                        border.width: 1
                        border.color: zoomResetMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                        Row {
                            id: zoomCenterRow
                            anchors.centerIn: parent
                            spacing: Style.spacingXS
                            DIcon { name: "zoom_in"; size: Style.iconSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: Math.round(ImageService.zoom * 100) + "%"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }

                        MouseArea {
                            id: zoomResetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ImageService.resetZoom()
                            onWheel: wheel => {
                                if (wheel.angleDelta.y > 0) ImageService.zoomIn();
                                else if (wheel.angleDelta.y < 0) ImageService.zoomOut();
                            }
                        }

                        DTooltipHost {
                            target: zoomCenterBtn
                            hoverArea: zoomResetMouse
                            text: "Reset Zoom · Scroll to Zoom In / Out"
                            side: "top"
                        }
                    }

                    // "+" button (shown when hovered)
                    Rectangle {
                        implicitWidth: zoomHover.hovered ? Style.buttonHeightXS : 0
                        implicitHeight: Style.buttonHeightXS
                        opacity: zoomHover.hovered ? 1.0 : 0.0
                        visible: opacity > 0
                        clip: true
                        Behavior on implicitWidth { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                        topLeftRadius: zoomInMouse.containsMouse ? zoomContentRow.outerR : zoomContentRow.innerR
                        bottomLeftRadius: zoomInMouse.containsMouse ? zoomContentRow.outerR : zoomContentRow.innerR
                        topRightRadius: zoomContentRow.outerR
                        bottomRightRadius: zoomContentRow.outerR
                        color: zoomInMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                        border.width: 1
                        border.color: zoomInMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                        DIcon { anchors.centerIn: parent; name: "add"; size: 16; color: Theme.surfaceText }
                        MouseArea {
                            id: zoomInMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ImageService.zoomIn()
                        }
                    }
                }
            }

            // Dismiss inspector when clicking outside it
            MouseArea {
                anchors.fill: parent
                enabled: ImageService.inspectorOpen
                visible: enabled
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ImageService.inspectorOpen = false
                z: 92
            }

            // Slide-up EXIF Inspector Bottom Sheet
            ExifInspector {
                id: inspector
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(760, parent.width - 32)
                height: Math.min(Math.min(540, parent.height * 0.85), inspector.implicitHeight)
                property real openProgress: ImageService.inspectorOpen ? 1.0 : 0.0
                visible: openProgress > 0
                opacity: openProgress
                z: 95

                transform: Translate {
                    y: (1.0 - inspector.openProgress) * (inspector.height + 32)
                }

                Behavior on openProgress {
                    NumberAnimation {
                        duration: Theme.shortDuration
                        easing.type: Theme.standardEasing
                    }
                }
            }

            // Save As / Export Dialog
            SaveDialog {
                id: saveDialog
                anchors.fill: parent
                visible: ImageService.saveMode
                z: 100
                onCancelled: {
                    ImageService.saveMode = false;
                    saveDialog.cropRegion = null;
                }
                onSaved: {
                    ImageService.saveMode = false;
                    saveDialog.cropRegion = null;
                }
            }
        }
    }

    FileBrowserModal {
        id: openImageModal
        browserTitle: "Open Image"
        browserIcon: "image"
        parentModal: window
        fileExtensions: [
            "*.jpg", "*.jpeg", "*.png", "*.webp", "*.svg", "*.gif",
            "*.bmp", "*.avif", "*.heic", "*.heif", "*.jxl", "*.tif",
            "*.tiff", "*.exr", "*.hdr", "*.tga", "*.qoi", "*.psd", "*.dds"
        ]
        revealPath: ImageService.currentFilePath || ""
        onFileSelected: path => {
            ImageService.loadDirectoryFor(path);
            close();
        }
    }

    FileBrowserModal {
        id: addFolderModal
        folderMode: true
        browserTitle: "Add Album Folder"
        browserIcon: "create_new_folder"
        parentModal: window
        onFileSelected: path => {
            ImageService.addAlbumFolder(path);
            close();
        }
    }

    Connections {
        target: ImageService
        function onOpenFileDialogRequested() {
            openImageModal.revealPath = ImageService.currentFilePath || "";
            openImageModal.open();
        }
        function onOpenAddFolderDialogRequested() {
            addFolderModal.open();
        }
    }
}
