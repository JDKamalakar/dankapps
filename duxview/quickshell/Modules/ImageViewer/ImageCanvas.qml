import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtMultimedia
import QtQuick.VectorImage
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    clip: true

    readonly property string mediaPath: ImageService.gphotosFullMediaPath || ImageService.currentFilePath
    readonly property string source: {
        if (ImageService.gphotosFullMediaPath) return "file://" + encodeURI(ImageService.gphotosFullMediaPath).replace(/#/g, "%23").replace(/\?/g, "%3F");
        if (ImageService.currentRemoteUrl) return ImageService.currentRemoteUrl;
        if (!ImageService.currentFilePath) return "";
        const base = "file://" + encodeURI(ImageService.currentFilePath).replace(/#/g, "%23").replace(/\?/g, "%3F");
        return ImageService.reloadToken > 0 ? (base + "?v=" + ImageService.reloadToken) : base;
    }
    readonly property bool hasImage: ImageService.currentFilePath !== ""
    readonly property bool isSvg: /\.svg$/i.test(mediaPath)
    readonly property bool isVideo: ImageService.isVideoFile(mediaPath)
    property bool videoFillWindow: false
    property real overlayTopInset: 24

    function toggleVideoPlayPause() {
        if (!isVideo) return;
        if (videoPlayer.playbackState === MediaPlayer.PlayingState) {
            videoPlayer.pause();
            videoControlsArea.autoHidden = false;
            videoHideTimer.stop();
        } else {
            videoPlayer.play();
            videoControlsArea.autoHidden = false;
            videoHideTimer.restart();
        }
    }

    function seekVideo(deltaMs) {
        if (!isVideo) return;
        const dur = Math.max(0, videoPlayer.duration);
        videoPlayer.position = Math.max(0, Math.min(dur, videoPlayer.position + deltaMs));
    }

    function toggleVideoMute() {
        if (!isVideo) return;
        videoAudio.muted = !videoAudio.muted;
    }

    function toggleVideoFill() {
        if (!isVideo) return;
        videoFillWindow = !videoFillWindow;
    }
    readonly property bool hasAlpha: Boolean(ImageService.currentMeta && ImageService.currentMeta.filePath === ImageService.currentFilePath && ImageService.currentMeta.hasAlpha)
    readonly property bool canSwitchMedia: !ImageService.uiLocked && !ImageService.cropMode && !ImageService.drawMode && !ImageService.editMode && !ImageService.inspectorOpen && !ImageService.resizeMode && !ImageService.saveMode
    property int navDirection: 1
    property real slideOffset: 0

    onSourceChanged: {
        if (hasImage) {
            slideOffset = navDirection * 48;
            slideInAnim.restart();
        }
    }

    NumberAnimation {
        id: slideInAnim
        target: root
        property: "slideOffset"
        to: 0
        duration: Theme.mediumDuration
        easing.type: Easing.OutCubic
    }

    DropArea {
        anchors.fill: parent
        onDropped: drop => {
            if (drop.hasUrls && drop.urls.length > 0) {
                let urlStr = drop.urls[0].toString();
                if (urlStr.startsWith("file://")) {
                    urlStr = decodeURIComponent(urlStr.substring(7));
                }
                if (urlStr) {
                    ImageService.loadDirectoryFor(urlStr);
                    drop.acceptProposedAction();
                }
            }
        }
    }

    // Contrast background + checkerboard for transparent images
    Rectangle {
        anchors.fill: parent
        color: {
            switch (SettingsData.viewerBackgroundMode) {
            case "black": return "#000000";
            case "white": return "#ffffff";
            default: return Theme.surface;
            }
        }

        Canvas {
            id: checkerCanvas
            anchors.fill: parent
            opacity: (root.hasImage && root.hasAlpha) ? 0.5 : 0.0
            visible: opacity > 0
            onPaint: {
                const ctx = getContext("2d");
                const s = 16;
                ctx.fillStyle = Theme.surfaceContainerLowest;
                ctx.fillRect(0, 0, width, height);
                ctx.fillStyle = Theme.surfaceContainerLow;
                for (let y = 0; y < height; y += s) {
                    const rowEven = Math.floor(y / s) % 2 === 0;
                    for (let x = (rowEven ? 0 : s); x < width; x += s * 2) {
                        ctx.fillRect(x, y, s, s);
                    }
                }
            }
            Connections {
                target: Theme
                function onSurfaceContainerLowestChanged() { checkerCanvas.requestPaint(); }
                function onSurfaceContainerLowChanged() { checkerCanvas.requestPaint(); }
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }
    }

    property real topInset: 0
    property real bottomInset: 0
    property real minBottomInset: Style.spacingM
    property real safeCenterWidth: 0
    property real sideInset: 24

    readonly property real _rawImgW: (imageElement.status === Image.Ready && imageElement.implicitWidth > 0)
        ? imageElement.implicitWidth
        : (previewImage.implicitWidth > 0 ? previewImage.implicitWidth : (ImageService.currentMeta.width || 0))
    readonly property real _rawImgH: (imageElement.status === Image.Ready && imageElement.implicitHeight > 0)
        ? imageElement.implicitHeight
        : (previewImage.implicitHeight > 0 ? previewImage.implicitHeight : (ImageService.currentMeta.height || 0))
    readonly property bool _isQuarterTurn: Math.abs(Math.round(ImageService.rotation / 90)) % 2 === 1
    readonly property real _effImgW: _isQuarterTurn ? _rawImgH : _rawImgW
    readonly property real _effImgH: _isQuarterTurn ? _rawImgW : _rawImgH

    function _shouldUseCorridor(imgW, imgH, vpW, vpH) {
        if (ImageService.cropMode || imgW <= 0 || imgH <= 0 || vpW <= 0 || vpH <= 0 || safeCenterWidth <= 0)
            return false;
        const effW = _isQuarterTurn ? imgH : imgW;
        const effH = _isQuarterTurn ? imgW : imgH;
        const availW = Math.max(1, vpW - sideInset * 2);
        const shortAvailH = Math.max(1, vpH - topInset - bottomInset);
        const fullAvailH = Math.max(1, vpH - topInset - minBottomInset);
        const corridorW = Math.min(availW, safeCenterWidth);

        const scaleAbove = Math.min(availW / effW, shortAvailH / effH);
        const scaleCorridor = Math.min(corridorW / effW, fullAvailH / effH);
        return scaleCorridor > scaleAbove;
    }

    readonly property bool _useCorridorFit: _shouldUseCorridor(_rawImgW, _rawImgH, viewport.width, viewport.height)
    readonly property real effectiveBottomInset: _useCorridorFit ? minBottomInset : bottomInset

    function calcFitScale(imgW, imgH, vpW, vpH) {
        if (imgW <= 0 || imgH <= 0 || vpW <= 0 || vpH <= 0)
            return 1.0;
        const effW = _isQuarterTurn ? imgH : imgW;
        const effH = _isQuarterTurn ? imgW : imgH;
        const useCorridor = _shouldUseCorridor(imgW, imgH, vpW, vpH);
        const availW = useCorridor
            ? Math.max(1, Math.min(vpW - sideInset * 2, safeCenterWidth))
            : Math.max(1, vpW - sideInset * 2);
        const availH = Math.max(1, vpH - topInset - (useCorridor ? minBottomInset : bottomInset));
        const scaleX = availW / effW;
        const scaleY = availH / effH;
        return Math.min(scaleX, scaleY);
    }

    Item {
        id: viewport
        anchors.fill: parent
        visible: root.hasImage

        Item {
            id: container
            width: root.isVideo
                ? (root.videoFillWindow ? viewport.width : Math.max(1, viewport.width - root.sideInset * 2))
                : (imageElement.paintedWidth > 0 ? imageElement.paintedWidth : imageElement.width)
            height: root.isVideo
                ? (root.videoFillWindow ? viewport.height : Math.max(1, viewport.height - root.topInset - root.effectiveBottomInset))
                : (imageElement.paintedHeight > 0 ? imageElement.paintedHeight : imageElement.height)
            x: (viewport.width - width) / 2 + ImageService.panX + root.slideOffset
            y: (viewport.height + root.topInset - root.effectiveBottomInset - height) / 2 + ImageService.panY
            scale: ImageService.zoom
            rotation: ImageService.rotation

            Behavior on x {
                enabled: !ImageService.resettingTransform && !dragHandler.active
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing }
            }
            Behavior on y {
                enabled: !ImageService.resettingTransform && !dragHandler.active
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing }
            }
            Behavior on width {
                enabled: !ImageService.resettingTransform
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing }
            }
            Behavior on height {
                enabled: !ImageService.resettingTransform
                NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing }
            }

            Behavior on scale {
                enabled: !ImageService.resettingTransform
                NumberAnimation {
                    duration: Theme.mediumDuration
                    easing.type: Theme.standardEasing
                }
            }

            transform: [
                Scale {
                    origin.x: container.width / 2
                    origin.y: container.height / 2
                    xScale: ImageService.flipH ? -1 : 1
                    yScale: ImageService.flipV ? -1 : 1

                    Behavior on xScale {
                        enabled: !ImageService.resettingTransform
                        NumberAnimation {
                            duration: Theme.mediumDuration
                            easing.type: Theme.standardEasing
                        }
                    }

                    Behavior on yScale {
                        enabled: !ImageService.resettingTransform
                        NumberAnimation {
                            duration: Theme.mediumDuration
                            easing.type: Theme.standardEasing
                        }
                    }
                }
            ]

            Behavior on rotation {
                enabled: !ImageService.resettingTransform
                NumberAnimation {
                    duration: Theme.mediumDuration
                    easing.type: Theme.standardEasing
                }
            }

            // Instant low-res / cached preview while full-res is decoding asynchronously
            Image {
                id: previewImage
                anchors.centerIn: parent
                source: ImageService.previewThumbnail ? ("file://" + ImageService.previewThumbnail) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: true
                visible: !root.isVideo && opacity > 0
                opacity: (imageElement.status === Image.Ready) ? 0.0 : 1.0

                width: implicitWidth > 0 ? implicitWidth * fitScale : 400
                height: implicitHeight > 0 ? implicitHeight * fitScale : 300

                readonly property real fitScale: root.calcFitScale(implicitWidth, implicitHeight, viewport.width, viewport.height)

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.shortDuration
                        easing.type: Theme.standardEasing
                    }
                }
            }

            DLoadingIndicator {
                anchors.centerIn: parent
                visible: imageElement.visible && imageElement.status === Image.Loading
                z: 20
            }

            AnimatedImage {
                id: imageElement
                anchors.centerIn: parent
                source: root.source
                playing: ImageService.isPlaying
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                cache: true
                visible: !root.isVideo
                opacity: svgElement.visible ? 0.0 : (status === Image.Ready ? 1.0 : (previewImage.visible ? 0.0 : 1.0))

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.shortDuration
                        easing.type: Theme.standardEasing
                    }
                }

                onFrameCountChanged: {
                    ImageService.frameCount = frameCount;
                    ImageService.isAnimated = frameCount > 1;
                }

                onCurrentFrameChanged: {
                    ImageService.currentFrame = currentFrame;
                }

                onSourceChanged: {
                    ImageService.isPlaying = true;
                    ImageService.isAnimated = false;
                    ImageService.frameCount = 1;
                    currentFrame = 0;
                }

                onStatusChanged: {
                    if (status === Image.Ready) {
                        ImageService.frameCount = frameCount;
                        ImageService.isAnimated = frameCount > 1;
                    } else if (status === Image.Error) {
                        ImageService.isPlaying = false;
                        ImageService.isAnimated = false;
                        ImageService.frameCount = 1;
                        currentFrame = 0;
                    }
                }

                // Scale up or down to fit viewport initially if needed
                property real fitScale: root.calcFitScale(implicitWidth, implicitHeight, viewport.width, viewport.height)

                onFitScaleChanged: {
                    ImageService.fitScale = fitScale;
                }

                width: implicitWidth > 0 ? implicitWidth * fitScale : (previewImage.implicitWidth > 0 ? previewImage.width : 400)
                height: implicitHeight > 0 ? implicitHeight * fitScale : (previewImage.implicitHeight > 0 ? previewImage.height : 300)

                layer.enabled: SettingsData.viewerRoundedCorners
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: imageMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }

            Rectangle {
                id: imageMask
                anchors.fill: imageElement
                radius: Theme.cornerRadiusLarge
                visible: false
                layer.enabled: true
            }

            // AnimatedImage rasterizes SVGs at intrinsic size; draw them as scene-graph geometry so they stay sharp at any zoom
            VectorImage {
                id: svgElement
                anchors.fill: imageElement
                visible: !root.isVideo && root.isSvg && implicitWidth > 0
                source: root.isSvg ? root.source : ""
                fillMode: VectorImage.PreserveAspectFit
                preferredRendererType: VectorImage.CurveRenderer
            }

            // In-app Video Player
            MediaPlayer {
                id: videoPlayer
                source: (root.isVideo && !ImageService.galleryMode) ? root.source : ""
                audioOutput: AudioOutput { id: videoAudio; volume: 1.0; muted: false }
                videoOutput: videoOutput
                onSourceChanged: {
                    if (source && source.toString() !== "") {
                        position = 0;
                        play();
                    } else {
                        stop();
                    }
                }
            }

            Connections {
                target: ImageService
                function onGalleryModeChanged() {
                    if (ImageService.galleryMode) {
                        videoPlayer.stop();
                    } else if (root.isVideo) {
                        videoPlayer.position = 0;
                        videoPlayer.play();
                    }
                }
            }

            VideoOutput {
                id: videoOutput
                anchors.fill: parent
                visible: root.isVideo
                fillMode: root.videoFillWindow ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit

                layer.enabled: SettingsData.viewerRoundedCorners && width > 0 && height > 0
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: videoMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }

            Item {
                id: videoMask
                width: Math.max(1, videoOutput.width)
                height: Math.max(1, videoOutput.height)
                visible: false
                layer.enabled: true
                layer.smooth: true

                Rectangle {
                    readonly property rect cr: videoOutput.contentRect
                    readonly property bool validCr: cr.width > 0 && cr.height > 0
                    x: validCr ? Math.max(0, cr.x) : 0
                    y: validCr ? Math.max(0, cr.y) : 0
                    width: validCr ? Math.max(1, Math.min(videoMask.width, cr.x + cr.width) - x) : videoMask.width
                    height: validCr ? Math.max(1, Math.min(videoMask.height, cr.y + cr.height) - y) : videoMask.height
                    radius: Theme.cornerRadiusLarge
                    color: "#ffffff"
                }
            }
        }


        // Pinch handler for trackpad gestures
        PinchHandler {
            target: null
            enabled: !ImageService.cropMode && !ImageService.drawMode
            onScaleChanged: delta => {
                ImageService.zoom = Math.max(ImageService.minZoom, Math.min(ImageService.maxZoom, ImageService.zoom * delta));
            }
        }

        // Drag handler to pan when zoomed
        DragHandler {
            id: dragHandler
            target: null
            enabled: !ImageService.cropMode && !ImageService.drawMode
            onTranslationChanged: delta => {
                ImageService.panX += delta.x;
                ImageService.panY += delta.y;
            }
        }

        Timer {
            id: videoClickTimer
            interval: 220
            repeat: false
            onTriggered: root.toggleVideoPlayPause()
        }

        // MouseArea for click play/pause, double-click, drag, and mouse wheel zoom
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            hoverEnabled: false
            enabled: !ImageService.cropMode && !ImageService.drawMode

            onClicked: mouse => {
                if (root.isVideo && !ImageService.uiLocked && mouse.button === Qt.LeftButton && !dragHandler.active) {
                    const localPt = mapToItem(videoOutput, mouse.x, mouse.y);
                    const cr = videoOutput.contentRect;
                    const inVideo = (cr.width > 0 && cr.height > 0)
                        ? (localPt.x >= cr.x && localPt.x <= cr.x + cr.width && localPt.y >= cr.y && localPt.y <= cr.y + cr.height)
                        : (localPt.x >= 0 && localPt.x <= videoOutput.width && localPt.y >= 0 && localPt.y <= videoOutput.height);
                    if (inVideo)
                        videoClickTimer.restart();
                }
            }

            onWheel: wheel => {
                const factor = wheel.angleDelta.y > 0 ? 1.25 : (1.0 / 1.25);
                ImageService.zoomAt(factor, wheel.x, wheel.y, viewport.width, viewport.height, root.topInset, root.effectiveBottomInset);
                wheel.accepted = true;
            }

            onDoubleClicked: {
                videoClickTimer.stop();
                if (Math.abs(ImageService.zoom - 1.0) < 0.1) {
                    ImageService.zoom = 2.0;
                } else {
                    ImageService.resetZoom();
                }
            }
        }
    }

    // Empty State Browser View
    Item {
        id: emptyState
        anchors.fill: parent
        visible: !root.hasImage && !ImageService.galleryMode

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 20

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 88
                height: 88
                radius: 44
                color: Theme.surfaceContainerHigh
                border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                border.width: 1

                DIcon {
                    anchors.centerIn: parent
                    name: "add_photo_alternate"
                    size: 44
                    color: Theme.primary
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No Image Open"
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Theme.fontWeightBold
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Drag and drop an image here, or browse files"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: openBtnRow.implicitWidth + Style.spacingXL
                implicitHeight: Style.buttonHeightS
                radius: height / 2
                color: openBtnMouse.containsMouse
                    ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.85)
                    : Theme.primary

                RowLayout {
                    id: openBtnRow
                    anchors.centerIn: parent
                    spacing: Style.spacingS

                    DIcon {
                        name: "folder_open"
                        size: Style.iconSizeMedium
                        color: Theme.primaryText
                    }

                    StyledText {
                        text: "Open Image (Ctrl+O)"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightBold
                        color: Theme.primaryText
                    }
                }

                MouseArea {
                    id: openBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.openFileDialog()
                }
            }
        }
    }

    // Previous / Next overlay edge buttons (hovering edges reveals subtle arrows)
    MouseArea {
        id: prevArrowArea
        anchors.left: parent.left
        anchors.leftMargin: Style.spacingM
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 64
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        visible: root.canSwitchMedia && root.hasImage && ImageService.fileList.length > 1
        onClicked: { root.navDirection = -1; ImageService.prevImage(); }

        Rectangle {
            anchors.fill: parent
            radius: (prevArrowArea.containsMouse || prevArrowArea.pressed) ? width / 2 : 6
            color: prevArrowArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
            border.width: 1
            border.color: prevArrowArea.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: prevArrowArea.pressed ? 0.94 : (prevArrowArea.containsMouse ? 1.05 : 1.0)
            opacity: prevArrowArea.containsMouse ? 1.0 : 0.75

            Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.shorterDuration; easing.type: Theme.standardEasing } }

            DIcon {
                anchors.centerIn: parent
                name: "chevron_left"
                size: Style.iconSize
                color: prevArrowArea.containsMouse ? Theme.primary : Theme.surfaceText
            }
        }
    }

    MouseArea {
        id: nextArrowArea
        anchors.right: parent.right
        anchors.rightMargin: Style.spacingM
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 64
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        visible: root.canSwitchMedia && root.hasImage && ImageService.fileList.length > 1
        onClicked: { root.navDirection = 1; ImageService.nextImage(); }

        Rectangle {
            anchors.fill: parent
            radius: (nextArrowArea.containsMouse || nextArrowArea.pressed) ? width / 2 : 6
            color: nextArrowArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
            border.width: 1
            border.color: nextArrowArea.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            scale: nextArrowArea.pressed ? 0.94 : (nextArrowArea.containsMouse ? 1.05 : 1.0)
            opacity: nextArrowArea.containsMouse ? 1.0 : 0.75

            Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.shorterDuration; easing.type: Theme.standardEasing } }

            DIcon {
                anchors.centerIn: parent
                name: "chevron_right"
                size: Style.iconSize
                color: nextArrowArea.containsMouse ? Theme.primary : Theme.surfaceText
            }
        }
    }

    // Top-center Google Photos full-resolution / video fetch status pill (outside transformed container)
    Rectangle {
        id: fullResLoadingPill
        readonly property bool showError: !ImageService.gphotosFullMediaLoading && ImageService.gphotosFullMediaError !== ""
        anchors.top: parent.top
        anchors.topMargin: root.overlayTopInset
        anchors.horizontalCenter: parent.horizontalCenter
        z: 65
        implicitWidth: Math.min(parent.width - 32, fullResRow.implicitWidth + 24)
        implicitHeight: 38
        radius: 19
        color: showError ? Theme.withAlpha(Theme.errorContainer, 0.94) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.92)
        border.width: 1
        border.color: showError ? Theme.error : Theme.withAlpha(Theme.outlineVariant, 0.5)
        opacity: (!ImageService.galleryMode && (ImageService.gphotosFullMediaLoading || showError)) ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on anchors.topMargin { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Row {
            id: fullResRow
            anchors.centerIn: parent
            spacing: 8

            DLoadingIndicator {
                visible: ImageService.gphotosFullMediaLoading
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter
            }

            DIcon {
                visible: fullResLoadingPill.showError
                name: "cloud_off"
                size: 16
                color: Theme.onErrorContainer
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: fullResLoadingPill.showError
                    ? ImageService.gphotosFullMediaError
                    : (ImageService.currentIsVideo ? "Loading full video..." : "Loading full resolution...")
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: fullResLoadingPill.showError ? Theme.onErrorContainer : Theme.surfaceText
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // Fixed Bottom-center Video Controls Dock (outside transformed container, auto-hides)
    Item {
        id: videoControlsArea
        visible: root.isVideo && !ImageService.uiLocked && !ImageService.inspectorOpen
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.spacingXL
        width: Math.min(620, parent.width - 120)
        height: Style.buttonHeightM
        z: 60

        property bool autoHidden: false

        HoverHandler {
            id: videoDockHover
            onHoveredChanged: {
                if (hovered) {
                    videoControlsArea.autoHidden = false;
                    videoHideTimer.stop();
                } else if (videoPlayer.playbackState === MediaPlayer.PlayingState) {
                    videoHideTimer.restart();
                }
            }
        }

        Timer {
            id: videoHideTimer
            interval: 2500
            repeat: false
            running: root.isVideo && videoPlayer.playbackState === MediaPlayer.PlayingState && !videoDockHover.hovered && !videoControlsArea.autoHidden
            onTriggered: videoControlsArea.autoHidden = true
        }

        Rectangle {
            id: videoControlsDock
            anchors.fill: parent
            radius: Style.cornerRadiusXL
            color: Style.foregroundColor(Style.surfaceContainerHigh, false)
            border.color: Style.withAlpha(Style.primary, 0.22)
            border.width: 1
            opacity: (!videoControlsArea.autoHidden || videoDockHover.hovered || videoPlayer.playbackState !== MediaPlayer.PlayingState) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            function fmtTime(ms) {
                const s = Math.max(0, Math.floor((ms || 0) / 1000));
                const m = Math.floor(s / 60);
                const r = s % 60;
                return m + ":" + (r < 10 ? "0" : "") + r;
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.spacingM
                anchors.rightMargin: Style.spacingM
                spacing: Style.spacingS

                DActionButton {
                    iconName: videoPlayer.playbackState === MediaPlayer.PlayingState ? "pause" : "play_arrow"
                    iconSize: 18
                    buttonSize: Style.buttonHeightXS
                    onClicked: videoPlayer.playbackState === MediaPlayer.PlayingState ? videoPlayer.pause() : videoPlayer.play()
                }

                StyledText {
                    text: videoControlsDock.fmtTime(videoPlayer.position)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                DSlider {
                    id: videoSeekSlider
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    minimum: 0
                    maximum: Math.max(1, videoPlayer.duration)
                    value: videoPlayer.position
                    showValue: true
                    function formatValue(v) {
                        return videoControlsDock.fmtTime(v);
                    }
                    onSliderValueChanged: val => {
                        if (Math.abs(val - videoPlayer.position) > 500) {
                            videoPlayer.position = val;
                        }
                    }
                }

                StyledText {
                    text: videoControlsDock.fmtTime(videoPlayer.duration)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DActionButton {
                    iconName: videoAudio.muted ? "volume_off" : "volume_up"
                    iconSize: 18
                    buttonSize: Style.buttonHeightXS
                    onClicked: videoAudio.muted = !videoAudio.muted
                }

                DActionButton {
                    iconName: root.videoFillWindow ? "fullscreen_exit" : "fullscreen"
                    iconSize: 18
                    buttonSize: Style.buttonHeightXS
                    tooltipText: root.videoFillWindow ? "Fit to Window" : "Fill Window"
                    tooltipSide: "top"
                    onClicked: root.videoFillWindow = !root.videoFillWindow
                }
            }
        }
    }
}
