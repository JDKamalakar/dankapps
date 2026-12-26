import QtQuick
import QtQuick.Controls
import QtQuick.Effects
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

    title: ImageService.galleryMode ? "Gallery — DUX Gallery" : (ImageService.currentFileName ? (ImageService.currentFileName + " — DUX Gallery") : "DUX Gallery")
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
            if (event.key === Qt.Key_Q && (event.modifiers & Qt.ControlModifier)) {
                Qt.quit();
                event.accepted = true;
                return;
            }
            switch (event.key) {
            // Navigation
            case Qt.Key_Left:
                if (canvas.isVideo && !ImageService.galleryMode && (event.modifiers & Qt.ShiftModifier)) {
                    canvas.seekVideo(-SettingsData.videoSeekStepSeconds * 1000);
                } else if (canvas.canSwitchMedia) {
                    canvas.navDirection = -1;
                    ImageService.prevImage();
                }
                event.accepted = true;
                break;
            case Qt.Key_PageUp:
            case Qt.Key_Backspace:
                if (canvas.canSwitchMedia) { canvas.navDirection = -1; ImageService.prevImage(); }
                event.accepted = true;
                break;
            case Qt.Key_Right:
                if (canvas.isVideo && !ImageService.galleryMode && (event.modifiers & Qt.ShiftModifier)) {
                    canvas.seekVideo(SettingsData.videoSeekStepSeconds * 1000);
                } else if (canvas.canSwitchMedia) {
                    canvas.navDirection = 1;
                    ImageService.nextImage();
                }
                event.accepted = true;
                break;
            case Qt.Key_PageDown:
                if (canvas.canSwitchMedia) { canvas.navDirection = 1; ImageService.nextImage(); }
                event.accepted = true;
                break;
            case Qt.Key_Space:
                if (canvas.isVideo && !ImageService.galleryMode) {
                    canvas.toggleVideoPlayPause();
                } else if (ImageService.isAnimated && !ImageService.galleryMode) {
                    ImageService.togglePlayback();
                } else if (canvas.canSwitchMedia) {
                    canvas.navDirection = 1;
                    ImageService.nextImage();
                }
                event.accepted = true;
                break;
            case Qt.Key_M:
                if (canvas.isVideo && !ImageService.galleryMode) {
                    canvas.toggleVideoMute();
                    event.accepted = true;
                }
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
                } else if (!ImageService.galleryMode && !canvas.isVideo && ImageService.currentFilePath !== "") {
                    ImageService.toggleDrawMode();
                    event.accepted = true;
                }
                break;
            case Qt.Key_D:
                if (!ImageService.galleryMode && !canvas.isVideo && ImageService.currentFilePath !== "") {
                    ImageService.toggleDrawMode();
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
                if (!canvas.isVideo) ImageService.toggleCropMode();
                event.accepted = true;
                break;
            case Qt.Key_S:
                if (!(event.modifiers & Qt.ControlModifier) && !ImageService.galleryMode && !canvas.isVideo && ImageService.currentFilePath !== "") {
                    ImageService.toggleResizeMode();
                    event.accepted = true;
                }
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
                } else if (ImageService.galleryTab === "trash" || ImageService.currentFilePath.indexOf("/Trash/files/") !== -1) {
                    permDeleteConfirmPopup.open();
                } else {
                    deleteAnim.start();
                }
                event.accepted = true;
                break;
            case Qt.Key_Z:
                if (event.modifiers & Qt.ControlModifier) {
                    if (ImageService.drawMode) {
                        if (event.modifiers & Qt.ShiftModifier) {
                            drawOverlay.redoDraw();
                        } else {
                            drawOverlay.undoDraw();
                        }
                    } else if (event.modifiers & Qt.ShiftModifier) {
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
                } else if ((event.modifiers & Qt.ShiftModifier) && canvas.isVideo && !ImageService.galleryMode) {
                    canvas.toggleVideoFill();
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
                } else if (ImageService.resizeMode) {
                    ImageService.resizeMode = false;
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
                } else if (ImageService.drawMode) {
                    if (drawOverlay.strokes.length > 0 || textBoxModel.count > 0) {
                        discardDrawDialog.open();
                    } else {
                        ImageService.drawMode = false;
                    }
                    event.accepted = true;
                } else if (ImageService.cropMode) {
                    ImageService.cropMode = false;
                    event.accepted = true;
                } else if (ImageService.resizeMode) {
                    ImageService.resizeMode = false;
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
                running: !ImageService.galleryMode && !headerHover.hovered && !headerBarHover.hovered && !handleM.containsMouse && !headerBarBg.headerAutoHidden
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

            // Thin Drag Handle Strip (when Compositor title bars are off and Window layout === "handle")
            Item {
                id: windowDragHandleStrip
                visible: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle" && !ImageService.uiLocked
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: visible ? 16 : 0
                z: 60

                HoverHandler {
                    cursorShape: handleM.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                }

                MouseArea {
                    id: handleM
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onContainsMouseChanged: {
                        if (containsMouse && !ImageService.galleryMode) {
                            headerBarBg.headerAutoHidden = false;
                            headerHideTimer.stop();
                        }
                    }
                    onPressed: windowControls.tryStartMove()
                    onDoubleClicked: windowControls.tryToggleMaximize()
                }

                Rectangle {
                    id: windowDragHandlePill
                    anchors.centerIn: parent
                    width: 96
                    height: 4
                    radius: 2
                    color: handleM.containsMouse ? Theme.primary : Theme.withAlpha(Theme.surfaceText, 0.45)
                    Behavior on color { ColorAnimation { duration: Style.shortDuration } }
                }
            }

            // Top Header Bar — thin DankWindowHeader with centered title, expand & close
            Rectangle {
                id: headerBarBg
                property bool headerAutoHidden: false
                readonly property bool layoutAllowsHeader: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated" || !ImageService.galleryMode
                readonly property bool headerVisible: layoutAllowsHeader && !ImageService.uiLocked && (ImageService.galleryMode || !headerAutoHidden || headerHover.hovered || headerBarHover.hovered)
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: layoutAllowsHeader ? headerBar.implicitHeight : 0
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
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
                    onDeleteRequested: {
                    if (ImageService.galleryTab === "trash" || ImageService.currentFilePath.indexOf("/Trash/files/") !== -1) {
                        permDeleteConfirmPopup.open();
                    } else {
                        deleteAnim.start();
                    }
                }
                    onRestoreRequested: restoreConfirmPopup.open()
                    onPermanentDeleteRequested: permDeleteConfirmPopup.open()
                }
            }

            // Gallery View (Shown when dankview opens without an image or when returned to gallery)
            GalleryView {
                id: galleryView
                windowControls: windowControls
                targetWindow: window
                anchors.top: (windowDragHandleStrip.visible && ImageService.galleryMode) ? windowDragHandleStrip.bottom : headerBarBg.bottom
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

                SequentialAnimation {
                    id: restoreAnim
                    ParallelAnimation {
                        NumberAnimation { target: canvas; property: "scale"; to: 0.2; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "opacity"; to: 0.0; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "y"; to: -canvas.height * 0.35; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "x"; to: canvas.width * 0.35; duration: 220; easing.type: Easing.InCubic }
                    }
                    ScriptAction {
                        script: {
                            ImageService.restoreFromTrash(ImageService.currentFilePath);
                            ImageService.backToGallery();
                            canvas.scale = 1.0;
                            canvas.y = 0;
                            canvas.x = 0;
                            canvas.opacity = 1.0;
                        }
                    }
                }

                SequentialAnimation {
                    id: permDeleteAnim
                    ParallelAnimation {
                        NumberAnimation { target: canvas; property: "scale"; to: 0.2; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "opacity"; to: 0.0; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "y"; to: -canvas.height * 0.35; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "x"; to: canvas.width * 0.35; duration: 220; easing.type: Easing.InCubic }
                    }
                    ScriptAction {
                        script: {
                            ImageService.deletePermanently(ImageService.currentFilePath);
                            ImageService.backToGallery();
                            canvas.scale = 1.0;
                            canvas.y = 0;
                            canvas.x = 0;
                            canvas.opacity = 1.0;
                        }
                    }
                }

                Popup {
                    id: restoreConfirmPopup
                    parent: Overlay.overlay
                    anchors.centerIn: parent
                    modal: true
                    focus: true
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
                            StyledText { text: "Restore from Trash?"; font.pixelSize: Theme.fontSizeLarge; font.weight: Theme.fontWeightBold; color: Theme.surfaceText }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: "This item will be moved back to its original folder."
                            font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; wrapMode: Text.WordWrap
                        }
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 680; Layout.preferredHeight: 380
                            Layout.maximumWidth: 680; Layout.maximumHeight: 380
                            AnimatedImage {
                                id: viewerRestoreAnim
                                anchors.fill: parent
                                source: restoreConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Restore.webp" : ""
                                playing: restoreConfirmPopup.visible
                                fillMode: Image.PreserveAspectCrop
                                visible: false
                            }
                            Rectangle { id: viewerRestoreMask; anchors.fill: parent; radius: Theme.cornerRadiusL; visible: false; layer.enabled: true }
                            MultiEffect { anchors.fill: parent; source: viewerRestoreAnim; maskEnabled: true; maskSource: viewerRestoreMask }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            readonly property real outerR: Style.buttonHeightS / 2; readonly property real innerR: Theme.cornerRadiusS ?? 8
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: Style.buttonHeightS
                                topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                                topRightRadius: (rCanM.containsMouse || rCanM.pressed) ? parent.outerR : parent.innerR
                                bottomRightRadius: (rCanM.containsMouse || rCanM.pressed) ? parent.outerR : parent.innerR
                                color: rCanM.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
                                border.width: 1; border.color: Theme.error
                                Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "close"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } }
                                MouseArea { id: rCanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: restoreConfirmPopup.close() }
                            }
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: Style.buttonHeightS
                                topLeftRadius: (rOkM.containsMouse || rOkM.pressed) ? parent.outerR : parent.innerR
                                bottomLeftRadius: (rOkM.containsMouse || rOkM.pressed) ? parent.outerR : parent.innerR
                                topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                                color: rOkM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                                border.width: 1; border.color: Theme.primary
                                Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "restore"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Restore"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } }
                                MouseArea { id: rOkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { restoreConfirmPopup.close(); restoreAnim.start(); } }
                            }
                        }
                    }
                }

                Popup {
                    id: permDeleteConfirmPopup
                    parent: Overlay.overlay
                    anchors.centerIn: parent
                    modal: true
                    focus: true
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
                            StyledText { text: "Delete Permanently?"; font.pixelSize: Theme.fontSizeLarge; font.weight: Theme.fontWeightBold; color: Theme.surfaceText }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: "This item will be permanently deleted and cannot be recovered."
                            font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; wrapMode: Text.WordWrap
                        }
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 680; Layout.preferredHeight: 380
                            Layout.maximumWidth: 680; Layout.maximumHeight: 380
                            AnimatedImage {
                                id: viewerPermDelAnim
                                anchors.fill: parent
                                source: permDeleteConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Delete_Permanantly.webp" : ""
                                playing: permDeleteConfirmPopup.visible
                                fillMode: Image.PreserveAspectCrop
                                visible: false
                            }
                            Rectangle { id: viewerPermDelMask; anchors.fill: parent; radius: Theme.cornerRadiusL; visible: false; layer.enabled: true }
                            MultiEffect { anchors.fill: parent; source: viewerPermDelAnim; maskEnabled: true; maskSource: viewerPermDelMask }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            readonly property real outerR: Style.buttonHeightS / 2; readonly property real innerR: Theme.cornerRadiusS ?? 8
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: Style.buttonHeightS
                                topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                                topRightRadius: (pCanM.containsMouse || pCanM.pressed) ? parent.outerR : parent.innerR
                                bottomRightRadius: (pCanM.containsMouse || pCanM.pressed) ? parent.outerR : parent.innerR
                                color: pCanM.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
                                border.width: 1; border.color: Theme.error
                                Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "close"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } }
                                MouseArea { id: pCanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: permDeleteConfirmPopup.close() }
                            }
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: Style.buttonHeightS
                                topLeftRadius: (pOkM.containsMouse || pOkM.pressed) ? parent.outerR : parent.innerR
                                bottomLeftRadius: (pOkM.containsMouse || pOkM.pressed) ? parent.outerR : parent.innerR
                                topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                                color: pOkM.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
                                border.width: 1; border.color: Theme.error
                                Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "delete_forever"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Delete"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } }
                                MouseArea { id: pOkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { permDeleteConfirmPopup.close(); permDeleteAnim.start(); } }
                            }
                        }
                    }
                }

                SequentialAnimation {
                    id: deleteAnim
                    ParallelAnimation {
                        NumberAnimation { target: canvas; property: "scale"; to: 0.2; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "opacity"; to: 0.0; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "y"; to: -canvas.height * 0.35; duration: 220; easing.type: Easing.InCubic }
                        NumberAnimation { target: canvas; property: "x"; to: canvas.width * 0.35; duration: 220; easing.type: Easing.InCubic }
                    }
                    ScriptAction {
                        script: {
                            ImageService.moveToTrash();
                            canvas.scale = 1.0;
                            canvas.y = 0;
                            canvas.x = 60;
                        }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: canvas; property: "x"; to: 0; duration: 240; easing.type: Easing.OutCubic }
                        NumberAnimation { target: canvas; property: "opacity"; to: 1.0; duration: 240; easing.type: Easing.OutCubic }
                    }
                }

                ImageCanvas {
                    id: canvas
                    anchors.fill: parent
                    topInset: Style.spacingM
                    overlayTopInset: headerBarBg.headerVisible ? (headerBarBg.height + 12) : (windowDragHandleStrip.visible ? 28 : 16)
                    bottomInset: canvas.isVideo ? Style.spacingM : ((editFab.height > 0 ? editFab.height : Style.buttonHeightM) + editFab.anchors.bottomMargin + Style.spacingM)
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

                    onCropped: (x, y, w, h, shape, radius) => ImageService.executeCrop(x, y, w, h, shape, radius)
                    onSaveCopyRequested: (x, y, w, h, shape, radius) => ImageService.saveCropCopy(x, y, w, h, shape, radius)
                    onCopyRequested: (x, y, w, h, shape, radius) => ImageService.copyCropToClipboard(x, y, w, h, shape, radius)
                    onSaveAsRequested: (x, y, w, h, shape, radius) => {
                        ImageService.cropMode = false;
                        saveDialog.cropRegion = { x: x, y: y, w: w, h: h, shape: shape, radius: radius };
                        saveDialog.customDestPath = "";
                        ImageService.saveMode = true;
                    }
                    onCancelled: ImageService.cropMode = false
                }

                // In-app Draw / Annotate Overlay
                Item {
                    id: drawOverlay
                    anchors.fill: parent
                    visible: ImageService.drawMode
                    z: 30

                    // Block underlying ImageCanvas pan/drag while drawing
                    MouseArea {
                        anchors.fill: parent
                    }

                    property string toolMode: "pen" // "pen" | "text"
                    property color brushColor: "#ff3b30"
                    property real brushWidth: 4
                    property color textColor: "#ffffff"
                    property real textOpacity: 1.0
                    property color bgColor: "#000000"
                    property real bgOpacity: 0.75
                    property real textRadius: 8
                    property int textSize: 18
                    property string textFontFamily: Qt.application.font.family
                    property var strokes: []
                    property var undoOrder: [] // "stroke" | "text"
                    property var redoItems: []
                    property var currentStroke: null
                    property int selectedTextIndex: -1
                    property bool renderForSave: false

                    function undoDraw() {
                        if (undoOrder.length === 0) return;
                        const kind = undoOrder[undoOrder.length - 1];
                        undoOrder = undoOrder.slice(0, undoOrder.length - 1);
                        if (kind === "stroke" && strokes.length > 0) {
                            const last = strokes[strokes.length - 1];
                            strokes = strokes.slice(0, strokes.length - 1);
                            redoItems = redoItems.concat([{ kind: "stroke", data: last }]);
                            drawCanvas.requestPaint();
                        } else if (kind === "text" && textBoxModel.count > 0) {
                            const idx = textBoxModel.count - 1;
                            const tb = textBoxModel.get(idx);
                            const copy = {
                                x: tb.x, y: tb.y, boxW: tb.boxW, boxH: tb.boxH,
                                text: tb.text, textColor: tb.textColor, bgColor: tb.bgColor,
                                bgOpacity: tb.bgOpacity, radius: tb.radius,
                                fontSize: tb.fontSize, fontFamily: tb.fontFamily
                            };
                            textBoxModel.remove(idx);
                            if (selectedTextIndex >= textBoxModel.count) selectedTextIndex = textBoxModel.count - 1;
                            redoItems = redoItems.concat([{ kind: "text", data: copy }]);
                        }
                    }

                    function redoDraw() {
                        if (redoItems.length === 0) return;
                        const entry = redoItems[redoItems.length - 1];
                        redoItems = redoItems.slice(0, redoItems.length - 1);
                        if (entry.kind === "stroke") {
                            strokes = strokes.concat([entry.data]);
                            undoOrder = undoOrder.concat(["stroke"]);
                            drawCanvas.requestPaint();
                        } else if (entry.kind === "text") {
                            textBoxModel.append(entry.data);
                            undoOrder = undoOrder.concat(["text"]);
                            selectedTextIndex = textBoxModel.count - 1;
                        }
                    }

                    ListModel {
                        id: textBoxModel
                    }

                    Timer {
                        id: saveDrawTimer
                        interval: 60
                        repeat: false
                        onTriggered: {
                            const tmp = "/tmp/dankview_draw_" + Date.now() + ".png";
                            drawCanvas.grabToImage(function(result) {
                                const ok = result && result.saveToFile(tmp);
                                drawOverlay.renderForSave = false;
                                drawCanvas.requestPaint();
                                if (ok) {
                                    ImageService.saveDrawing(tmp);
                                } else {
                                    ImageService.drawMode = false;
                                }
                            });
                        }
                    }

                    onVisibleChanged: {
                        if (visible) {
                            toolMode = "pen";
                            strokes = [];
                            undoOrder = [];
                            redoItems = [];
                            currentStroke = null;
                            textBoxModel.clear();
                            selectedTextIndex = -1;
                            renderForSave = false;
                            drawCanvas.requestPaint();
                        }
                    }

                    Canvas {
                        id: drawCanvas
                        width: (ImageService.currentMeta.width || 1) * ImageService.fitScale
                        height: (ImageService.currentMeta.height || 1) * ImageService.fitScale
                        x: (parent.width - width) / 2 + ImageService.panX
                        y: (parent.height - height) / 2 + ImageService.panY
                        scale: ImageService.zoom
                        transformOrigin: Item.Center

                        Behavior on scale {
                            enabled: !ImageService.resettingTransform
                            NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing }
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            const all = drawOverlay.currentStroke ? drawOverlay.strokes.concat([drawOverlay.currentStroke]) : drawOverlay.strokes;
                            for (let i = 0; i < all.length; i++) {
                                const s = all[i];
                                if (!s || s.points.length < 2) continue;
                                ctx.beginPath();
                                ctx.strokeStyle = s.color;
                                ctx.lineWidth = s.width;
                                ctx.moveTo(s.points[0].x, s.points[0].y);
                                for (let j = 1; j < s.points.length; j++) {
                                    ctx.lineTo(s.points[j].x, s.points[j].y);
                                }
                                ctx.stroke();
                            }
                            if (drawOverlay.renderForSave) {
                                for (let i = 0; i < textBoxModel.count; i++) {
                                    const tb = textBoxModel.get(i);
                                    if (!tb.text || tb.text.length === 0) continue;
                                    const bx = tb.x, by = tb.y, bw = tb.boxW, bh = tb.boxH;
                                    const r = Math.min(tb.radius, Math.min(bw, bh) / 2);
                                    if (tb.bgOpacity > 0) {
                                        ctx.save();
                                        ctx.globalAlpha = tb.bgOpacity;
                                        ctx.fillStyle = tb.bgColor;
                                        ctx.beginPath();
                                        ctx.moveTo(bx + r, by);
                                        ctx.lineTo(bx + bw - r, by);
                                        ctx.quadraticCurveTo(bx + bw, by, bx + bw, by + r);
                                        ctx.lineTo(bx + bw, by + bh - r);
                                        ctx.quadraticCurveTo(bx + bw, by + bh, bx + bw - r, by + bh);
                                        ctx.lineTo(bx + r, by + bh);
                                        ctx.quadraticCurveTo(bx, by + bh, bx, by + bh - r);
                                        ctx.lineTo(bx, by + r);
                                        ctx.quadraticCurveTo(bx, by, bx + r, by);
                                        ctx.closePath();
                                        ctx.fill();
                                        ctx.restore();
                                    }
                                    ctx.fillStyle = tb.textColor;
                                    ctx.font = tb.fontSize + 'px "' + (tb.fontFamily || "sans-serif") + '"';
                                    ctx.textBaseline = "top";
                                    const lines = tb.text.split("\n");
                                    for (let l = 0; l < lines.length; l++) {
                                        ctx.fillText(lines[l], bx + 8, by + 6 + l * (tb.fontSize * 1.25));
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: (pressedButtons & Qt.MiddleButton) ? Qt.ClosedHandCursor : (drawOverlay.toolMode === "text" ? Qt.IBeamCursor : Qt.CrossCursor)
                            property real lastPanX: 0
                            property real lastPanY: 0
                            onPressed: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    const p = mapToItem(drawOverlay, mouse.x, mouse.y);
                                    lastPanX = p.x;
                                    lastPanY = p.y;
                                    return;
                                }
                                if (drawOverlay.toolMode === "text") {
                                    textBoxModel.append({
                                        x: Math.max(0, mouse.x - 40),
                                        y: Math.max(0, mouse.y - 16),
                                        boxW: 120,
                                        boxH: 36,
                                        text: "Text",
                                        textColor: drawOverlay.textColor.toString(),
                                        bgColor: drawOverlay.bgColor.toString(),
                                        bgOpacity: drawOverlay.bgOpacity,
                                        radius: drawOverlay.textRadius,
                                        fontSize: drawOverlay.textSize,
                                        fontFamily: drawOverlay.textFontFamily
                                    });
                                    drawOverlay.selectedTextIndex = textBoxModel.count - 1;
                                    drawOverlay.undoOrder = drawOverlay.undoOrder.concat(["text"]);
                                    drawOverlay.redoItems = [];
                                    return;
                                }
                                drawOverlay.currentStroke = {
                                    color: drawOverlay.brushColor.toString(),
                                    width: drawOverlay.brushWidth,
                                    points: [{ x: mouse.x, y: mouse.y }]
                                };
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return;
                                if (pressedButtons & Qt.MiddleButton) {
                                    const p = mapToItem(drawOverlay, mouse.x, mouse.y);
                                    ImageService.panX += (p.x - lastPanX);
                                    ImageService.panY += (p.y - lastPanY);
                                    lastPanX = p.x;
                                    lastPanY = p.y;
                                    return;
                                }
                                if (drawOverlay.toolMode !== "pen" || !drawOverlay.currentStroke) return;
                                drawOverlay.currentStroke.points.push({ x: mouse.x, y: mouse.y });
                                drawCanvas.requestPaint();
                            }
                            onReleased: mouse => {
                                if (mouse.button === Qt.MiddleButton) return;
                                if (drawOverlay.currentStroke) {
                                    drawOverlay.strokes = drawOverlay.strokes.concat([drawOverlay.currentStroke]);
                                    drawOverlay.undoOrder = drawOverlay.undoOrder.concat(["stroke"]);
                                    drawOverlay.redoItems = [];
                                    drawOverlay.currentStroke = null;
                                    drawCanvas.requestPaint();
                                }
                            }
                        }

                        // Live editable text boxes
                        Repeater {
                            model: textBoxModel
                            delegate: Rectangle {
                                id: tbRect
                                x: model.x
                                y: model.y
                                width: Math.max(60, tbEdit.implicitWidth + 16)
                                height: Math.max(28, tbEdit.implicitHeight + 12)
                                radius: model.radius
                                color: Qt.rgba(Qt.color(model.bgColor).r, Qt.color(model.bgColor).g, Qt.color(model.bgColor).b, model.bgOpacity)
                                border.width: drawOverlay.selectedTextIndex === index ? 1.5 : 0
                                border.color: Theme.primary
                                visible: !drawOverlay.renderForSave

                                onWidthChanged: textBoxModel.setProperty(index, "boxW", width)
                                onHeightChanged: textBoxModel.setProperty(index, "boxH", height)

                                MouseArea {
                                    anchors.fill: parent
                                    drag.target: tbRect
                                    onPressed: drawOverlay.selectedTextIndex = index
                                    onReleased: {
                                        textBoxModel.setProperty(index, "x", tbRect.x);
                                        textBoxModel.setProperty(index, "y", tbRect.y);
                                    }
                                    onDoubleClicked: tbEdit.forceActiveFocus()
                                }

                                TextEdit {
                                    id: tbEdit
                                    anchors.centerIn: parent
                                    text: model.text
                                    color: model.textColor
                                    font.pixelSize: model.fontSize
                                    font.family: model.fontFamily || Qt.application.font.family
                                    selectByMouse: true
                                    onTextChanged: textBoxModel.setProperty(index, "text", text)
                                    onActiveFocusChanged: if (activeFocus) drawOverlay.selectedTextIndex = index
                                }
                            }
                        }
                    }

                    // Bottom Draw Dock
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Style.spacingXL
                        implicitHeight: Style.buttonHeightM
                        implicitWidth: drawDockRow.implicitWidth + Style.spacingM * 2
                        radius: Style.cornerRadiusXL
                        color: Style.foregroundColor(Style.surfaceContainerHigh, false)
                        border.color: Style.withAlpha(Style.primary, 0.22)
                        border.width: 1
                        clip: true

                        Behavior on implicitWidth {
                            DAnim {
                                duration: M3E.spatialFastMs
                                easing.bezierCurve: M3E.curveFastSpatial
                            }
                        }

                    // Prevent clicks from passing through the annotation bar to the canvas
                        MouseArea {
                            anchors.fill: parent
                        }

                        Popup {
                            id: drawSavePrompt
                            parent: Overlay.overlay
                            anchors.centerIn: parent
                            modal: true
                            padding: 20
                            background: Rectangle {
                                radius: Style.cornerRadiusXL
                                color: Style.withAlpha(Style.surfaceContainerHigh, 0.85)
                                border.width: 1
                                border.color: Theme.outlineVariant
                            }
                            contentItem: ColumnLayout {
                                spacing: 12
                                StyledText { text: "Save Annotation"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.DemiBold; color: Theme.surfaceText }
                                StyledText { text: "Choose how to save your annotated image."; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    readonly property real outerR: Style.buttonHeightXS / 2
                                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                                    Rectangle {
                                        Layout.fillWidth: true; implicitHeight: Style.buttonHeightXS
                                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                                        topRightRadius: dCancelM.containsMouse ? parent.outerR : parent.innerR
                                        bottomRightRadius: dCancelM.containsMouse ? parent.outerR : parent.innerR
                                        color: dCancelM.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
                                        border.width: 1; border.color: Theme.error
                                        Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "close"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter } }
                                        MouseArea { id: dCancelM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawSavePrompt.close() }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; implicitHeight: Style.buttonHeightXS
                                        topLeftRadius: dSaveM.containsMouse ? parent.outerR : parent.innerR
                                        bottomLeftRadius: dSaveM.containsMouse ? parent.outerR : parent.innerR
                                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                                        color: dSaveM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                                        border.width: 1; border.color: Theme.primary
                                        Row { anchors.centerIn: parent; spacing: 4; DIcon { name: "copy_all"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Save Copy"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } }
                                        MouseArea {
                                            id: dSaveM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { drawSavePrompt.close(); drawOverlay.renderForSave = true; drawCanvas.requestPaint(); saveDrawTimer.restart(); }
                                        }
                                    }
                                }
                            }
                        }

                        Popup {
                            id: discardDrawDialog
                            parent: Overlay.overlay
                            anchors.centerIn: parent
                            modal: true
                            padding: 20
                            background: Rectangle {
                                radius: Style.cornerRadiusXL
                                color: Style.withAlpha(Style.surfaceContainerHigh, 0.85)
                                border.width: 1
                                border.color: Theme.outlineVariant
                            }
                            contentItem: ColumnLayout {
                                spacing: 14
                                StyledText {
                                    text: "Discard unsaved drawing?"
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.DemiBold
                                    color: Theme.surfaceText
                                }
                                StyledText {
                                    text: "You have unsaved annotations that will be lost."
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    readonly property real outerR: Style.buttonHeightXS / 2
                                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: Style.buttonHeightXS
                                        topLeftRadius: parent.outerR
                                        bottomLeftRadius: parent.outerR
                                        topRightRadius: (keepEditMouse.containsMouse || keepEditMouse.pressed) ? parent.outerR : parent.innerR
                                        bottomRightRadius: (keepEditMouse.containsMouse || keepEditMouse.pressed) ? parent.outerR : parent.innerR
                                        color: keepEditMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                                        border.width: 1
                                        border.color: keepEditMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                                        Row {
                                            anchors.centerIn: parent; spacing: 4
                                            DIcon { name: "edit"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                            StyledText { text: "Keep Editing"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea { id: keepEditMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: discardDrawDialog.close() }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: Style.buttonHeightXS
                                        topLeftRadius: (discardBtnMouse.containsMouse || discardBtnMouse.pressed) ? parent.outerR : parent.innerR
                                        bottomLeftRadius: (discardBtnMouse.containsMouse || discardBtnMouse.pressed) ? parent.outerR : parent.innerR
                                        topRightRadius: parent.outerR
                                        bottomRightRadius: parent.outerR
                                        color: discardBtnMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
                                        border.width: 1
                                        border.color: Theme.error
                                        Row {
                                            anchors.centerIn: parent; spacing: 4
                                            DIcon { name: "delete"; size: 16; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                            StyledText { text: "Discard"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea {
                                            id: discardBtnMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { discardDrawDialog.close(); ImageService.drawMode = false; }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            id: drawDockRow
                            anchors.centerIn: parent
                            spacing: Style.spacingS
                            readonly property real outerR: Style.buttonHeightXS / 2
                            readonly property real innerR: Theme.cornerRadiusS ?? 8

                            // 1. Cancel (First, error tinted)
                            Rectangle {
                                implicitWidth: drawCancelRow.implicitWidth + Theme.spacingM * 2
                                implicitHeight: Style.buttonHeightXS
                                topLeftRadius: drawDockRow.outerR
                                bottomLeftRadius: drawDockRow.outerR
                                topRightRadius: (drawCancelMouse.containsMouse || drawCancelMouse.pressed) ? drawDockRow.outerR : drawDockRow.innerR
                                bottomRightRadius: (drawCancelMouse.containsMouse || drawCancelMouse.pressed) ? drawDockRow.outerR : drawDockRow.innerR
                                color: drawCancelMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
                                border.width: 1
                                border.color: Theme.error

                                Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    id: drawCancelRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    DIcon { name: "close"; size: 16; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: drawCancelMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ImageService.drawMode = false
                                }
                            }

                            // Pen & Text separate segmented pair
                            RowLayout {
                                spacing: 4

                                Rectangle {
                                    implicitWidth: Style.buttonHeightXS
                                    implicitHeight: Style.buttonHeightXS
                                    topLeftRadius: drawDockRow.outerR
                                    bottomLeftRadius: drawDockRow.outerR
                                    topRightRadius: (drawOverlay.toolMode === "pen" || penToolMouse.containsMouse) ? drawDockRow.outerR : drawDockRow.innerR
                                    bottomRightRadius: (drawOverlay.toolMode === "pen" || penToolMouse.containsMouse) ? drawDockRow.outerR : drawDockRow.innerR
                                    color: drawOverlay.toolMode === "pen" ? Theme.withAlpha(Theme.primary, 0.28) : (penToolMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.16) : Theme.surfaceContainerHighest)
                                    border.width: 1
                                    border.color: (drawOverlay.toolMode === "pen" || penToolMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                                    DIcon { anchors.centerIn: parent; name: "draw"; size: 16; color: drawOverlay.toolMode === "pen" ? Theme.primary : Theme.surfaceText }
                                    MouseArea { id: penToolMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawOverlay.toolMode = "pen" }
                                    DTooltipHost { target: parent; hoverArea: penToolMouse; text: "Annotate (Pen)"; side: "top" }
                                }

                                Rectangle {
                                    implicitWidth: Style.buttonHeightXS
                                    implicitHeight: Style.buttonHeightXS
                                    topLeftRadius: (drawOverlay.toolMode === "text" || textToolMouse.containsMouse) ? drawDockRow.outerR : drawDockRow.innerR
                                    bottomLeftRadius: (drawOverlay.toolMode === "text" || textToolMouse.containsMouse) ? drawDockRow.outerR : drawDockRow.innerR
                                    topRightRadius: drawDockRow.outerR
                                    bottomRightRadius: drawDockRow.outerR
                                    color: drawOverlay.toolMode === "text" ? Theme.withAlpha(Theme.primary, 0.28) : (textToolMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.16) : Theme.surfaceContainerHighest)
                                    border.width: 1
                                    border.color: (drawOverlay.toolMode === "text" || textToolMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                                    DIcon { anchors.centerIn: parent; name: "title"; size: 16; color: drawOverlay.toolMode === "text" ? Theme.primary : Theme.surfaceText }
                                    MouseArea { id: textToolMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: drawOverlay.toolMode = "text" }
                                    DTooltipHost { target: parent; hoverArea: textToolMouse; text: "Add Text Box"; side: "top" }
                                }
                            }

                            // Pen color swatches (in pen mode, first/mid/last segmented)
                            RowLayout {
                                visible: drawOverlay.toolMode === "pen"
                                spacing: 4
                                Repeater {
                                    model: ["#ff3b30", "#ffcc00", "#34c759", "#007aff", "#ffffff", "#000000"]
                                    delegate: Rectangle {
                                        readonly property bool isSel: drawOverlay.brushColor.toString() === modelData
                                        width: 24; height: 24
                                        topLeftRadius: (index === 0 || isSel) ? 12 : 6
                                        bottomLeftRadius: (index === 0 || isSel) ? 12 : 6
                                        topRightRadius: (index === 5 || isSel) ? 12 : 6
                                        bottomRightRadius: (index === 5 || isSel) ? 12 : 6
                                        color: modelData
                                        border.width: isSel ? 2 : 1
                                        border.color: isSel ? Theme.primary : Theme.outlineVariant
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: drawOverlay.brushColor = modelData
                                        }
                                    }
                                }
                            }

                            // Text Color Custom Dropdown (with color swatches + 1% Opacity Slider)
                            Rectangle {
                                id: textColorDropBtn
                                visible: drawOverlay.toolMode === "text"
                                implicitWidth: textColRow.implicitWidth + 16
                                implicitHeight: Style.buttonHeightXS
                                radius: drawDockRow.innerR
                                color: textColorMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHighest
                                border.width: 1
                                border.color: textColorPopup.visible || textColorMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                                Row {
                                    id: textColRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle { width: 12; height: 12; radius: 6; color: drawOverlay.textColor; border.width: 1; border.color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Text"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    DIcon { name: "arrow_drop_down"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: textColorMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: textColorPopup.visible ? textColorPopup.close() : textColorPopup.open()
                                }

                                Popup {
                                    id: textColorPopup
                                    y: -implicitHeight - 10
                                    padding: 14
                                    background: Rectangle {
                                        radius: Style.cornerRadiusXL
                                        color: Style.floatingSurface
                                        border.width: 1
                                        border.color: Theme.outlineVariant
                                    }
                                    contentItem: ColumnLayout {
                                        spacing: 10
                                        RowLayout {
                                            Layout.fillWidth: true
                                            DIcon { name: "title"; size: 14; color: Theme.surfaceVariantText }
                                            StyledText { text: "TEXT"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceVariantText; Layout.fillWidth: true }
                                            StyledText {
                                                readonly property var colorNames: ({ "#ffffff": "White", "#000000": "Black", "#ff3b30": "Red", "#ffcc00": "Yellow", "#34c759": "Green", "#007aff": "Blue" })
                                                text: colorNames[drawOverlay.textColor.toString()] || "Custom"
                                                font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText
                                            }
                                        }
                                        Row {
                                            spacing: 4
                                            Repeater {
                                                model: ["#ffffff", "#000000", "#ff3b30", "#ffcc00", "#34c759", "#007aff"]
                                                delegate: Rectangle {
                                                    readonly property bool isSel: drawOverlay.textColor.toString() === modelData
                                                    width: 28; height: 28
                                                    topLeftRadius: isSel ? 8 : (index === 0 ? 14 : 6)
                                                    bottomLeftRadius: isSel ? 8 : (index === 0 ? 14 : 6)
                                                    topRightRadius: isSel ? 8 : (index === 5 ? 14 : 6)
                                                    bottomRightRadius: isSel ? 8 : (index === 5 ? 14 : 6)
                                                    color: modelData
                                                    border.width: 1
                                                    border.color: Theme.outlineVariant
                                                    DIcon {
                                                        anchors.centerIn: parent; name: "check"; size: 15
                                                        visible: parent.isSel
                                                        color: (modelData === "#ffffff" || modelData === "#ffcc00") ? "#000000" : "#ffffff"
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            drawOverlay.textColor = modelData;
                                                            if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "textColor", modelData);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // BG Color Custom Dropdown (with color swatches + 1% Opacity Slider)
                            Rectangle {
                                id: bgColorDropBtn
                                visible: drawOverlay.toolMode === "text"
                                implicitWidth: bgColRow.implicitWidth + 16
                                implicitHeight: Style.buttonHeightXS
                                radius: drawDockRow.innerR
                                color: bgColorMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHighest
                                border.width: 1
                                border.color: bgColorPopup.visible || bgColorMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                                Row {
                                    id: bgColRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle { width: 12; height: 12; radius: 6; color: drawOverlay.bgColor; border.width: 1; border.color: Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "BG"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    DIcon { name: "arrow_drop_down"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: bgColorMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bgColorPopup.visible ? bgColorPopup.close() : bgColorPopup.open()
                                }

                                Popup {
                                    id: bgColorPopup
                                    y: -implicitHeight - 10
                                    padding: 14
                                    background: Rectangle {
                                        radius: Style.cornerRadiusXL
                                        color: Style.floatingSurface
                                        border.width: 1
                                        border.color: Theme.outlineVariant
                                    }
                                    contentItem: ColumnLayout {
                                        spacing: 10
                                        RowLayout {
                                            Layout.fillWidth: true
                                            DIcon { name: "format_color_fill"; size: 14; color: Theme.surfaceVariantText }
                                            StyledText { text: "BACKGROUND"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceVariantText; Layout.fillWidth: true }
                                            StyledText {
                                                readonly property var colorNames: ({ "#000000": "Black", "#ffffff": "White", "#ff3b30": "Red", "#ffcc00": "Yellow", "#34c759": "Green", "#007aff": "Blue" })
                                                text: colorNames[drawOverlay.bgColor.toString()] || "Custom"
                                                font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText
                                            }
                                        }
                                        Row {
                                            spacing: 4
                                            Repeater {
                                                model: ["#000000", "#ffffff", "#ff3b30", "#ffcc00", "#34c759", "#007aff"]
                                                delegate: Rectangle {
                                                    readonly property bool isSel: drawOverlay.bgColor.toString() === modelData
                                                    width: 28; height: 28
                                                    topLeftRadius: isSel ? 8 : (index === 0 ? 14 : 6)
                                                    bottomLeftRadius: isSel ? 8 : (index === 0 ? 14 : 6)
                                                    topRightRadius: isSel ? 8 : (index === 5 ? 14 : 6)
                                                    bottomRightRadius: isSel ? 8 : (index === 5 ? 14 : 6)
                                                    color: modelData
                                                    border.width: 1
                                                    border.color: Theme.outlineVariant
                                                    DIcon {
                                                        anchors.centerIn: parent; name: "check"; size: 15
                                                        visible: parent.isSel
                                                        color: (modelData === "#ffffff" || modelData === "#ffcc00") ? "#000000" : "#ffffff"
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            drawOverlay.bgColor = modelData;
                                                            if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "bgColor", modelData);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.outlineVariant; opacity: 0.25 }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            DIcon { name: "opacity"; size: 14; color: Theme.surfaceText }
                                            StyledText { text: "Opacity"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; Layout.fillWidth: true }
                                            Rectangle {
                                                implicitWidth: bgOpLbl.implicitWidth + 14; implicitHeight: 22; radius: 11
                                                color: Theme.surfaceContainerHighest
                                                StyledText { id: bgOpLbl; anchors.centerIn: parent; text: Math.round(bgOpacitySlider.value) + "%"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText }
                                            }
                                        }
                                        DSlider {
                                            id: bgOpacitySlider
                                            Layout.fillWidth: true
                                            minimum: 0; maximum: 100
                                            value: Math.round(drawOverlay.bgOpacity * 100)
                                            onSliderValueChanged: val => {
                                                drawOverlay.bgOpacity = val / 100.0;
                                                if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "bgOpacity", drawOverlay.bgOpacity);
                                            }
                                        }
                                    }
                                }
                            }

                            // Roundness Dropdown (with Slider)
                            Rectangle {
                                visible: drawOverlay.toolMode === "text"
                                implicitWidth: 68
                                implicitHeight: Style.buttonHeightXS
                                radius: drawDockRow.innerR
                                color: radiusDropMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHighest
                                border.width: 1
                                border.color: radiusPopup.visible || radiusDropMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                                Row {
                                    id: radiusColRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    DIcon { name: "rounded_corner"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: Math.round(drawOverlay.textRadius); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    DIcon { name: "arrow_drop_down"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: radiusDropMouse
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: radiusPopup.visible ? radiusPopup.close() : radiusPopup.open()
                                }

                                Popup {
                                    id: radiusPopup
                                    y: -implicitHeight - 10
                                    padding: 10
                                    background: Rectangle { radius: Style.cornerRadiusL; color: Style.floatingSurface; border.width: 1; border.color: Theme.outlineVariant }
                                    contentItem: RowLayout {
                                        spacing: 8
                                        StyledText { text: "Radius"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText }
                                        DSlider {
                                            id: radiusSlider
                                            implicitWidth: 130
                                            minimum: 0; maximum: 32
                                            value: Math.round(drawOverlay.textRadius)
                                            onSliderValueChanged: val => {
                                                drawOverlay.textRadius = val;
                                                if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "radius", val);
                                            }
                                        }
                                        StyledText { text: Math.round(radiusSlider.value); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText }
                                    }
                                }
                            }

                            // Text Size Dropdown
                            DDropdown {
                                visible: drawOverlay.toolMode === "text"
                                compactMode: true
                                openUpwards: true
                                dropdownWidth: 82
                                Layout.preferredWidth: 82
                                Layout.preferredHeight: Style.buttonHeightXS
                                Layout.maximumHeight: Style.buttonHeightXS
                                options: ["12", "14", "18", "24", "32", "48"]
                                optionValues: ["12", "14", "18", "24", "32", "48"]
                                currentValue: String(drawOverlay.selectedTextIndex >= 0 ? textBoxModel.get(drawOverlay.selectedTextIndex).fontSize : drawOverlay.textSize)
                                onValueChanged: value => {
                                    const sz = parseInt(value) || 18;
                                    drawOverlay.textSize = sz;
                                    if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "fontSize", sz);
                                }
                            }

                            // Font Family Dropdown (Popup ListView for fast, reliable selection)
                            Rectangle {
                                visible: drawOverlay.toolMode === "text"
                                implicitWidth: 120
                                implicitHeight: Style.buttonHeightXS
                                radius: drawDockRow.innerR
                                color: fontDropMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.surfaceContainerHighest
                                border.width: 1
                                border.color: fontPopup.visible || fontDropMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                                Row {
                                    id: fontBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    StyledText {
                                        text: drawOverlay.selectedTextIndex >= 0 ? (textBoxModel.get(drawOverlay.selectedTextIndex).fontFamily || drawOverlay.textFontFamily) : drawOverlay.textFontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        color: Theme.surfaceText
                                        elide: Text.ElideRight
                                        width: Math.min(95, implicitWidth)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    DIcon { name: "arrow_drop_down"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: fontDropMouse
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: fontPopup.visible ? fontPopup.close() : fontPopup.open()
                                }

                                Popup {
                                    id: fontPopup
                                    y: -260 - 10
                                    width: 220
                                    height: 260
                                    padding: 8
                                    onOpened: { fontSearchField.text = ""; fontSearchField.forceActiveFocus(); }
                                    background: Rectangle { radius: Style.cornerRadiusL; color: Style.floatingSurface; border.width: 1; border.color: Theme.outlineVariant }
                                    contentItem: ColumnLayout {
                                        spacing: 6
                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 30
                                            radius: 6
                                            color: Theme.surfaceContainerHighest
                                            border.width: 1
                                            border.color: fontSearchField.activeFocus ? Theme.primary : Theme.outlineVariant
                                            TextInput {
                                                id: fontSearchField
                                                anchors.fill: parent
                                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: Theme.surfaceText
                                                font.pixelSize: Theme.fontSizeSmall
                                                clip: true
                                                StyledText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Search fonts..."
                                                    color: Theme.surfaceVariantText
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    visible: fontSearchField.text.length === 0
                                                }
                                            }
                                        }
                                        ListView {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true
                                            model: {
                                                const q = fontSearchField.text.trim().toLowerCase();
                                                const all = Qt.fontFamilies();
                                                if (!q) return all;
                                                return all.filter(f => f.toLowerCase().indexOf(q) !== -1);
                                            }
                                            delegate: Rectangle {
                                                width: ListView.view.width
                                                height: 30
                                                radius: 6
                                                color: fontItemMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : "transparent"
                                                StyledText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left; anchors.leftMargin: 8
                                                    anchors.right: parent.right; anchors.rightMargin: 8
                                                    text: modelData
                                                    font.family: modelData
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    color: Theme.surfaceText
                                                    elide: Text.ElideRight
                                                }
                                                MouseArea {
                                                    id: fontItemMouse
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        drawOverlay.textFontFamily = modelData;
                                                        if (drawOverlay.selectedTextIndex >= 0) textBoxModel.setProperty(drawOverlay.selectedTextIndex, "fontFamily", modelData);
                                                        fontPopup.close();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Undo (Middle)
                            Rectangle {
                                implicitWidth: Style.buttonHeightXS
                                implicitHeight: Style.buttonHeightXS
                                radius: (drawUndoMouse.containsMouse || drawUndoMouse.pressed) ? drawDockRow.outerR : drawDockRow.innerR
                                color: drawUndoMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                                border.width: 1
                                border.color: drawUndoMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                DIcon { anchors.centerIn: parent; name: "undo"; size: 16; color: drawUndoMouse.containsMouse ? Theme.primary : Theme.surfaceText }

                                MouseArea {
                                    id: drawUndoMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: drawOverlay.undoDraw()
                                }
                            }

                            // Save (Last)
                            Rectangle {
                                implicitWidth: drawSaveRow.implicitWidth + Theme.spacingM * 2
                                implicitHeight: Style.buttonHeightXS
                                topLeftRadius: (drawSaveMouse.containsMouse || drawSaveMouse.pressed) ? drawDockRow.outerR : drawDockRow.innerR
                                bottomLeftRadius: (drawSaveMouse.containsMouse || drawSaveMouse.pressed) ? drawDockRow.outerR : drawDockRow.innerR
                                topRightRadius: drawDockRow.outerR
                                bottomRightRadius: drawDockRow.outerR
                                color: drawSaveMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                                border.width: 1
                                border.color: Theme.primary

                                Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    id: drawSaveRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    DIcon { name: "check"; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Save"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                }

                                MouseArea {
                                    id: drawSaveMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: drawSavePrompt.open()
                                }
                            }
                        }
                    }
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
                                                   !ImageService.drawMode &&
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
                                                   !ImageService.drawMode &&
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

            // Resize Image Modal
            Rectangle {
                id: resizeModal
                anchors.centerIn: parent
                width: 380
                implicitHeight: resizeCol.implicitHeight + 40
                radius: Style.cornerRadiusXL
                color: Style.withAlpha(Style.surfaceContainerHigh, 0.85)
                border.width: 1
                border.color: Theme.outlineVariant
                z: 85
                visible: opacity > 0
                opacity: ImageService.resizeMode ? 1.0 : 0.0
                scale: ImageService.resizeMode ? 1.0 : 0.92
                Behavior on opacity { DAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                property int origW: ImageService.currentMeta.width || 1
                property int origH: ImageService.currentMeta.height || 1
                property bool lockAspect: true

                onVisibleChanged: {
                    if (visible) {
                        origW = ImageService.currentMeta.width || 1;
                        origH = ImageService.currentMeta.height || 1;
                        resizeWField.text = String(origW);
                        resizeHField.text = String(origH);
                    }
                }

                ColumnLayout {
                    id: resizeCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        DIcon { name: "photo_size_select_large"; size: 18; color: Theme.primary }
                        StyledText { text: "Resize Image"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.DemiBold; color: Theme.surfaceText; Layout.fillWidth: true }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; height: 34; radius: 8
                            color: Theme.surfaceContainerHighest; border.width: 1; border.color: resizeWField.activeFocus ? Theme.primary : Theme.outlineVariant
                            TextInput {
                                id: resizeWField
                                anchors.fill: parent; anchors.margins: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall
                                validator: IntValidator { bottom: 1; top: 16384 }
                                onTextEdited: {
                                    const w = parseInt(text);
                                    if (resizeModal.lockAspect && w > 0 && resizeModal.origW > 0) {
                                        resizeHField.text = String(Math.max(1, Math.round(w * resizeModal.origH / resizeModal.origW)));
                                    }
                                }
                            }
                        }
                        DActionButton {
                            iconName: resizeModal.lockAspect ? "link" : "link_off"
                            iconSize: 16; buttonSize: 32
                            tooltipText: "Lock Aspect Ratio"
                            onClicked: resizeModal.lockAspect = !resizeModal.lockAspect
                        }
                        Rectangle {
                            Layout.fillWidth: true; height: 34; radius: 8
                            color: Theme.surfaceContainerHighest; border.width: 1; border.color: resizeHField.activeFocus ? Theme.primary : Theme.outlineVariant
                            TextInput {
                                id: resizeHField
                                anchors.fill: parent; anchors.margins: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall
                                validator: IntValidator { bottom: 1; top: 16384 }
                                onTextEdited: {
                                    const h = parseInt(text);
                                    if (resizeModal.lockAspect && h > 0 && resizeModal.origH > 0) {
                                        resizeWField.text = String(Math.max(1, Math.round(h * resizeModal.origW / resizeModal.origH)));
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property real outerR: Style.buttonHeightXS / 2
                        readonly property real innerR: Theme.cornerRadiusS ?? 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                            topRightRadius: (rCancelM.containsMouse || rCancelM.pressed) ? parent.outerR : parent.innerR
                            bottomRightRadius: (rCancelM.containsMouse || rCancelM.pressed) ? parent.outerR : parent.innerR
                            color: rCancelM.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
                            border.width: 1; border.color: Theme.error
                            scale: rCancelM.pressed ? 0.94 : (rCancelM.containsMouse ? 1.04 : 1.0)
                            Behavior on topRightRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Row {
                                anchors.centerIn: parent; spacing: 4
                                DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: rCancelM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ImageService.resizeMode = false }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Style.buttonHeightXS
                            radius: (rCopyM.containsMouse || rCopyM.pressed) ? parent.outerR : parent.innerR
                            color: rCopyM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                            border.width: 1; border.color: rCopyM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                            scale: rCopyM.pressed ? 0.94 : (rCopyM.containsMouse ? 1.04 : 1.0)
                            Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Row {
                                anchors.centerIn: parent; spacing: 4
                                DIcon { name: "copy_all"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Save Copy"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: rCopyM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ImageService.executeResize(parseInt(resizeWField.text) || 0, parseInt(resizeHField.text) || 0, false) }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: (rOverM.containsMouse || rOverM.pressed) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (rOverM.containsMouse || rOverM.pressed) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                            color: rOverM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                            border.width: 1; border.color: Theme.primary
                            scale: rOverM.pressed ? 0.94 : (rOverM.containsMouse ? 1.04 : 1.0)
                            Behavior on topLeftRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Row {
                                anchors.centerIn: parent; spacing: 4
                                DIcon { name: "save"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Overwrite"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: rOverM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ImageService.executeResize(parseInt(resizeWField.text) || 0, parseInt(resizeHField.text) || 0, true) }
                        }
                    }
                }
            }

            // Undo Delete Dock (in Image Viewer mode)
            Rectangle {
                id: viewerUndoDock
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.spacingXL
                implicitHeight: Style.buttonHeightM
                implicitWidth: viewerUndoRow.implicitWidth + Style.spacingM * 2
                radius: Style.cornerRadiusXL
                color: Style.foregroundColor(Style.surfaceContainerHigh, false)
                border.color: Style.withAlpha(Style.primary, 0.22)
                border.width: 1
                z: 75
                visible: opacity > 0
                opacity: (!ImageService.galleryMode && ImageService.undoAvailable && !ImageService.cropMode && !ImageService.drawMode) ? 1.0 : 0.0
                scale: opacity > 0 ? 1.0 : 0.88

                Behavior on opacity { DAnim { duration: M3E.effectsDefaultMs; easing.bezierCurve: M3E.curveDefaultEffects } }
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                RowLayout {
                    id: viewerUndoRow
                    anchors.centerIn: parent
                    spacing: Style.spacingS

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
                            implicitWidth: vUndoBtnRow.implicitWidth + Theme.spacingM * 2
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: parent.outerR
                            bottomLeftRadius: parent.outerR
                            topRightRadius: (vUndoMouse.containsMouse || vUndoMouse.pressed) ? parent.outerR : parent.innerR
                            bottomRightRadius: (vUndoMouse.containsMouse || vUndoMouse.pressed) ? parent.outerR : parent.innerR
                            color: vUndoMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                            border.width: 1
                            border.color: Theme.primary
                            Row {
                                id: vUndoBtnRow
                                anchors.centerIn: parent
                                spacing: 4
                                DIcon { name: "undo"; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Undo"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: vUndoMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ImageService.undoTrash() }
                        }

                        Rectangle {
                            implicitWidth: Style.buttonHeightXS
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: (vDismissMouse.containsMouse || vDismissMouse.pressed) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (vDismissMouse.containsMouse || vDismissMouse.pressed) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR
                            bottomRightRadius: parent.outerR
                            color: vDismissMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                            border.width: 1
                            border.color: vDismissMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                            DIcon { anchors.centerIn: parent; name: "close"; size: 16; color: Theme.surfaceText }
                            MouseArea { id: vDismissMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ImageService.dismissUndo() }
                        }
                    }
                }
            }

            // Dismiss inspector when clicking outside it (below headerBarBg so Info button stays clickable)
            MouseArea {
                anchors.fill: parent
                enabled: ImageService.inspectorOpen
                visible: enabled
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ImageService.inspectorOpen = false
                z: 38
            }

            // Slide-up EXIF Inspector Bottom Sheet
            ExifInspector {
                id: inspector
                anchors.top: parent.top
                anchors.topMargin: Style.spacingM
                anchors.right: parent.right
                anchors.rightMargin: Style.spacingM
                width: Math.min(440, parent.width - 32)
                height: Math.min(Math.min(640, parent.height - headerBarBg.height - 32), inspector.implicitHeight)
                property real openProgress: ImageService.inspectorOpen ? 1.0 : 0.0
                visible: openProgress > 0
                opacity: openProgress
                z: 95

                transform: Translate {
                    x: (1.0 - inspector.openProgress) * (inspector.width + 32)
                }

                onDeleteRequested: {
                    if (ImageService.galleryTab === "trash" || ImageService.currentFilePath.indexOf("/Trash/files/") !== -1) {
                        permDeleteConfirmPopup.open();
                    } else {
                        deleteAnim.start();
                    }
                }

                Behavior on openProgress {
                    NumberAnimation {
                        duration: 250
                        easing.type: Easing.OutCubic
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
