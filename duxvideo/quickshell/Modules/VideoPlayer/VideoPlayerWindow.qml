import QtQuick
import QtQuick.Effects
import QtMultimedia
import QtCore
import QtQuick
import QtQuick.Effects
import QtQuick
import QtQuick.Controls
import QtQuick
import QtQuick.Effects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.DCommon.FileBrowser
import "."

FloatingWindow {
    id: window

    readonly property alias videoCanvas: videoCanvas
    property var pipVideoOutput: null

    title: VideoService.currentFileName ? (VideoService.currentFileName + " — DUX Video Player") : "DUX Video Player"
    minimumSize: Qt.size(480, 360)
    implicitWidth: 1050
    implicitHeight: 700
    color: (!VideoService.galleryMode && (VideoService.uiLocked || !window.showOverlays)) ? "#000000" : Theme.windowSurface
    Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 250 } }
    surfaceFormat.opaque: false
    visible: !VideoService.pipMode
    fullscreen: VideoService.isFullscreen

    property bool showOverlays: true
    onShowOverlaysChanged: rootContent.forceActiveFocus()

    Connections {
        target: VideoService
        function onGalleryModeChanged() {
            if (!VideoService.galleryMode) {
                window.showOverlays = true;
                if (SettingsData.autoHideControls)
                    hideOverlaysTimer.restart();
            }
        }
        function onCurrentFilePathChanged() {
            if (!VideoService.galleryMode && VideoService.currentFilePath !== "") {
                window.showOverlays = true;
                if (SettingsData.autoHideControls)
                    hideOverlaysTimer.restart();
            }
        }
    }

    Connections {
        target: SettingsData
        function onAutoHideControlsChanged() {
            if (!SettingsData.autoHideControls) {
                hideOverlaysTimer.stop();
                window.showOverlays = true;
            } else if (!VideoService.galleryMode && VideoService.isPlaying) {
                hideOverlaysTimer.restart();
            }
        }
    }
    property string inAppToastText: ""
    property bool inAppToastVisible: false

    function showInAppToast(msg) {
        inAppToastText = msg;
        inAppToastVisible = true;
        inAppToastTimer.restart();
    }

    Timer {
        id: inAppToastTimer
        interval: 1200
        repeat: false
        onTriggered: window.inAppToastVisible = false
    }

    Timer {
        id: hideOverlaysTimer
        interval: (bottomBar.anyMenuOpen || VideoService.playlistDrawerOpen) ? 10000 : 1500
        repeat: false
        onTriggered: {
            if (SettingsData.autoHideControls && !headerHover.hovered && !bottomHover.hovered && !pillHover.hovered && !VideoService.inspectorOpen && VideoService.isPlaying) {
                bottomBar.closeAllMenus();
                VideoService.playlistDrawerOpen = false;
                window.showOverlays = false;
            }
        }
    }

    Item {
        id: rootContent
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Q) {
                window.visible = false;
                Qt.quit();
                event.accepted = true;
                return;
            }
            const ctrlShift = (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier);
            if (!VideoService.galleryMode && ctrlShift) {
                if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                    videoCanvas.zoomIn();
                    showInAppToast("Zoom: " + Math.round(videoCanvas.zoomFactor * 100) + "%");
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Minus || event.key === Qt.Key_Underscore) {
                    videoCanvas.zoomOut();
                    showInAppToast("Zoom: " + Math.round(videoCanvas.zoomFactor * 100) + "%");
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_0 || event.key === Qt.Key_ParenRight) {
                    videoCanvas.resetZoom();
                    showInAppToast("Zoom: 100%");
                    event.accepted = true;
                    return;
                }
                if (videoCanvas.zoomFactor > 1.0 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
                    const step = 40;
                    if (event.key === Qt.Key_Left) videoCanvas.panBy(step, 0);
                    else if (event.key === Qt.Key_Right) videoCanvas.panBy(-step, 0);
                    else if (event.key === Qt.Key_Up) videoCanvas.panBy(0, step);
                    else if (event.key === Qt.Key_Down) videoCanvas.panBy(0, -step);
                    event.accepted = true;
                    return;
                }
            }
            if (!VideoService.galleryMode && (event.key === Qt.Key_Less || event.key === Qt.Key_Greater || ((event.modifiers & Qt.ShiftModifier) && (event.key === Qt.Key_Comma || event.key === Qt.Key_Period)))) {
                const speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0, 4.0];
                let idx = speeds.indexOf(VideoService.playbackRate);
                if (idx < 0) idx = 3;
                const dec = (event.key === Qt.Key_Less || event.key === Qt.Key_Comma);
                const nextIdx = Math.max(0, Math.min(speeds.length - 1, idx + (dec ? -1 : 1)));
                VideoService.playbackRate = speeds[nextIdx];
                showInAppToast("Speed: " + speeds[nextIdx] + "x");
                event.accepted = true;
                return;
            }
            switch (event.key) {
            // Playback & Seeking
            case Qt.Key_Space:
                VideoService.togglePlay();
                event.accepted = true;
                break;
            case Qt.Key_C:
                if (!VideoService.galleryMode) {
                    const tracks = VideoService.subtitleTracks || [];
                    const cur = VideoService.activeSubtitleTrack;
                    const next = cur + 1 >= tracks.length ? -1 : cur + 1;
                    VideoService.requestSubtitleTrack(next);
                    const lbl = next < 0 ? "Off" : (tracks[next] ? tracks[next].label : ("Track " + (next + 1)));
                    showInAppToast("Subtitles: " + lbl);
                    event.accepted = true;
                }
                break;
            case Qt.Key_X:
                if (!VideoService.galleryMode) {
                    const tracks = VideoService.audioTracks || [];
                    if (tracks.length > 0) {
                        const next = (VideoService.activeAudioTrack + 1) % tracks.length;
                        VideoService.requestAudioTrack(next);
                        showInAppToast("Audio: " + (tracks[next] ? tracks[next].label : ("Track " + (next + 1))));
                    } else {
                        showInAppToast("Audio: Default");
                    }
                    event.accepted = true;
                }
                break;
            case Qt.Key_Z:
                if (!VideoService.galleryMode) {
                    VideoService.playlistLoopMode = VideoService.playlistLoopMode === 0 ? 2 : 0;
                    showInAppToast("Loop: " + (VideoService.playlistLoopMode !== 0 ? "On" : "Off"));
                    event.accepted = true;
                }
                break;
            case Qt.Key_F:
                VideoService.isFullscreen = !VideoService.isFullscreen;
                event.accepted = true;
                break;
            case Qt.Key_Left:
                VideoService.keyboardSeekBy(event.modifiers & Qt.ShiftModifier ? -30000 : -10000);
                event.accepted = true;
                break;
            case Qt.Key_Right:
                VideoService.keyboardSeekBy(event.modifiers & Qt.ShiftModifier ? 30000 : 10000);
                event.accepted = true;
                break;
            case Qt.Key_Up:
            case Qt.Key_VolumeUp:
                VideoService.setVolume(VideoService.volume + 0.05);
                showInAppToast("Volume: " + Math.round(VideoService.volume * 100) + "%");
                event.accepted = true;
                break;
            case Qt.Key_Down:
            case Qt.Key_VolumeDown:
                VideoService.setVolume(VideoService.volume - 0.05);
                showInAppToast("Volume: " + Math.round(VideoService.volume * 100) + "%");
                event.accepted = true;
                break;
            case Qt.Key_M:
            case Qt.Key_VolumeMute:
                VideoService.toggleMute();
                showInAppToast(VideoService.isMuted ? "Muted" : ("Volume: " + Math.round(VideoService.volume * 100) + "%"));
                event.accepted = true;
                break;

            // Navigation
            case Qt.Key_PageUp:
                VideoService.prevVideo();
                event.accepted = true;
                break;
            case Qt.Key_Backspace:
                if (!VideoService.galleryMode) {
                    VideoService.minimizeToMiniPlayer();
                    event.accepted = true;
                }
                break;
            case Qt.Key_PageDown:
                VideoService.nextVideo();
                event.accepted = true;
                break;

            // File & Clipboard Actions
            case Qt.Key_O:
                VideoService.openFileDialog();
                event.accepted = true;
                break;
            case Qt.Key_C:
                VideoService.copyPathToClipboard();
                event.accepted = true;
                break;
            case Qt.Key_Delete:
            case Qt.Key_D:
                VideoService.moveToTrash();
                event.accepted = true;
                break;
            case Qt.Key_Z:
            case Qt.Key_U:
                VideoService.undoTrash();
                event.accepted = true;
                break;

            // Window & View Controls
            case Qt.Key_P:
                if (event.modifiers & Qt.ControlModifier) {
                    VideoService.togglePip();
                } else if (VideoService.fileList.length > 0) {
                    VideoService.playlistDrawerOpen = !VideoService.playlistDrawerOpen;
                }
                event.accepted = true;
                break;
            case Qt.Key_F:
            case Qt.Key_F11:
                windowControls.tryToggleMaximize();
                event.accepted = true;
                break;
            case Qt.Key_I:
                VideoService.toggleInspector();
                event.accepted = true;
                break;
            case Qt.Key_V:
                if (!VideoService.galleryMode) {
                    VideoService.cycleVideoFitMode();
                    event.accepted = true;
                }
                break;
            case Qt.Key_K:
            case Qt.Key_L:
            case Qt.Key_Tab:
                VideoService.toggleLockUI();
                event.accepted = true;
                break;

            // Modal & Window Dismiss
            case Qt.Key_Escape:
                if (VideoService.uiLocked) {
                    VideoService.uiLocked = false;
                    window.showOverlays = true;
                    hideOverlaysTimer.restart();
                    event.accepted = true;
                } else if (VideoService.inspectorOpen) {
                    VideoService.inspectorOpen = false;
                    event.accepted = true;
                } else if (VideoService.isFullscreen) {
                    VideoService.toggleFullscreen();
                    event.accepted = true;
                } else if (!VideoService.galleryMode) {
                    VideoService.returnToGallery();
                    event.accepted = true;
                } else if (VideoService.galleryMode && galleryView.handleEscape()) {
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

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPositionChanged: {
                if (!VideoService.uiLocked) {
                    window.showOverlays = true;
                    hideOverlaysTimer.restart();
                }
            }
        }

        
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
            color: (!VideoService.galleryMode && (VideoService.uiLocked || !window.showOverlays)) ? "#000000" : Theme.windowSurface
    Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 250 } }
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
            border.width: window.maximized ? 0 : 1
            clip: !window.maximized

            // Main Video Canvas
            VideoCanvas {
                id: videoCanvas
                pipVideoOutput: window.pipVideoOutput
                WheelHandler {
                    enabled: !VideoService.galleryMode && !VideoService.uiLocked
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        if (event.modifiers & Qt.ControlModifier) {
                            if (event.angleDelta.y > 0) videoCanvas.zoomInAt(point.position.x, point.position.y);
                            else if (event.angleDelta.y < 0) videoCanvas.zoomOutAt(point.position.x, point.position.y);
                            showInAppToast("Zoom: " + Math.round(videoCanvas.zoomFactor * 100) + "%");
                            event.accepted = true;
                        } else if (event.angleDelta.y !== 0) {
                            VideoService.setVolume(VideoService.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05));
                            showInAppToast("Volume: " + Math.round(VideoService.volume * 100) + "%");
                            event.accepted = true;
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    visible: !VideoService.galleryMode && !VideoService.uiLocked
                    acceptedButtons: Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            VideoService.isPlaying = false;
                            playerContextMenu.anchorX = mouse.x;
                            playerContextMenu.anchorY = mouse.y;
                            playerContextMenu.x = Math.min(mouse.x, parent.width - playerContextMenu.width - 12);
                            playerContextMenu.y = Math.min(mouse.y, parent.height - playerContextMenu.height - 12);
                            playerContextMenu.open();
                        }
                    }
                }
                anchors.fill: parent
                visible: !VideoService.galleryMode
            }

            // Smooth crossfade overlay when advancing between bookmarked sections
            Rectangle {
                id: bmTransitionOverlay
                anchors.fill: parent
                color: "#000000"
                opacity: 0.0
                visible: opacity > 0.01
                z: 40
                SequentialAnimation {
                    id: bmTransitionAnim
                    NumberAnimation { target: bmTransitionOverlay; property: "opacity"; from: 0.0; to: 0.92; duration: 150; easing.type: Easing.InCubic }
                    PauseAnimation { duration: 90 }
                    NumberAnimation { target: bmTransitionOverlay; property: "opacity"; from: 0.92; to: 0.0; duration: 280; easing.type: Easing.OutCubic }
                }
                Connections {
                    target: VideoService
                    function onBookmarkTransitionRequested() {
                        if (!VideoService.galleryMode) bmTransitionAnim.restart();
                    }
                    function onDisplayModeToast(msg) {
                        if (!VideoService.galleryMode) showInAppToast(msg);
                    }
                }
            }

            // Video Library / Gallery View
            VideoGalleryView {
                id: galleryView
                anchors.fill: parent
                windowControls: windowControls
                targetWindow: window
                visible: VideoService.galleryMode
            }

            // In-app bottom-right Mini Player (PiP-style with enter/exit animation)
            Rectangle {
                id: miniPlayerCard
                readonly property bool isActive: VideoService.miniPlayerMode && VideoService.galleryMode && VideoService.currentFilePath !== ""
                readonly property real miniAspect: (videoCanvas.videoOutputItem.sourceRect.width > 0 && videoCanvas.videoOutputItem.sourceRect.height > 0)
                    ? (videoCanvas.videoOutputItem.sourceRect.width / videoCanvas.videoOutputItem.sourceRect.height)
                    : (16 / 9)
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 20
                width: 420
                height: Math.round(420 / miniAspect)
                radius: 16
                color: "#000000"
                clip: true
                layer.enabled: true
                z: 60
                border.width: 1
                border.color: Qt.alpha(Theme.outlineVariant, 0.4)

                transformOrigin: Item.BottomRight
                opacity: isActive ? 1.0 : 0.0
                visible: opacity > 0
                scale: isActive ? 1.0 : 0.2
                Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

                HoverHandler { id: miniHover }

                ShaderEffectSource {
                    id: miniPlayerVideoOutput
                    anchors.fill: parent
                    sourceItem: videoCanvas.videoOutputItem
                    live: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: miniPlayerVideoOutput
                    source: miniPlayerVideoOutput
                    maskEnabled: true
                    maskSource: miniMaskRect
                }

                Rectangle {
                    id: miniMaskRect
                    anchors.fill: parent
                    radius: 16
                    layer.enabled: true
                    visible: false
                }

                Rectangle {
                    visible: VideoService.activeSubtitleTrack >= 0 && videoCanvas.subtitleText !== ""
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: miniHover.hovered ? 56 : 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 24, miniSubText.implicitWidth + 16)
                    height: miniSubText.implicitHeight + 8
                    radius: SettingsData.subtitleCornerRadius
                    color: SettingsData.subtitleShowContainer ? Qt.alpha(SettingsData.subtitleContainerColor, SettingsData.subtitleContainerOpacity / 100.0) : "transparent"
                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 150 } }

                    Text {
                        id: miniSubText
                        anchors.centerIn: parent
                        width: parent.width - 16
                        text: videoCanvas.subtitleText
                        color: SettingsData.subtitleTextColor
                        font.pixelSize: Math.max(11, Math.round(SettingsData.subtitleFontSize * 0.68))
                        font.family: Theme.fontFamily
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        style: SettingsData.subtitleShowContainer ? Text.Normal : Text.Outline
                        styleColor: "#000000"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: VideoService.expandFromMiniPlayer()
                }

                RowLayout {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 8
                    spacing: 4
                    opacity: miniHover.hovered ? 1.0 : 0.0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    readonly property int btnSize: 30
                    readonly property real outerR: btnSize / 2
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Rectangle {
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: miniExpM.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: miniExpM.containsMouse ? parent.outerR : parent.innerR
                        color: miniExpM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "open_in_full"; size: 15; color: miniExpM.containsMouse ? Theme.primary : Theme.surfaceText }
                        MouseArea { id: miniExpM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.expandFromMiniPlayer() }
                    }

                    Rectangle {
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        topLeftRadius: miniCloseM.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: miniCloseM.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        color: miniCloseM.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "close"; size: 15; color: miniCloseM.containsMouse ? Theme.error : Theme.surfaceText }
                        MouseArea { id: miniCloseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { VideoService.miniPlayerMode = false; VideoService.returnToGallery(); } }
                    }
                }

                // Bottom-center grouped playback controls (matching PiP)
                RowLayout {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    opacity: miniHover.hovered ? 1.0 : 0.0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    readonly property int btnSize: 32
                    readonly property real outerR: btnSize / 2
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Rectangle {
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: miniBackM.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: miniBackM.containsMouse ? parent.outerR : parent.innerR
                        color: miniBackM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "replay_10"; size: 16; color: miniBackM.containsMouse ? Theme.primary : Theme.surfaceText }
                        MouseArea { id: miniBackM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(-10000) }
                    }

                    Rectangle {
                        visible: VideoService.fileList.length > 1
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        radius: miniPrevM.containsMouse ? parent.outerR : parent.innerR
                        color: miniPrevM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "skip_previous"; size: 16; color: miniPrevM.containsMouse ? Theme.primary : Theme.surfaceText }
                        MouseArea { id: miniPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.prevVideo() }
                    }

                    Rectangle {
                        implicitWidth: parent.btnSize + 6; implicitHeight: parent.btnSize
                        radius: miniPlayM.containsMouse ? parent.outerR : parent.innerR
                        color: Qt.alpha(Theme.primary, 0.85)
                        DIcon { anchors.centerIn: parent; name: VideoService.isPlaying ? "pause" : "play_arrow"; size: 18; color: Theme.primaryText }
                        MouseArea { id: miniPlayM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.isPlaying = !VideoService.isPlaying }
                    }

                    Rectangle {
                        visible: VideoService.fileList.length > 1
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        radius: miniNextM.containsMouse ? parent.outerR : parent.innerR
                        color: miniNextM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "skip_next"; size: 16; color: miniNextM.containsMouse ? Theme.primary : Theme.surfaceText }
                        MouseArea { id: miniNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.nextVideo() }
                    }

                    Rectangle {
                        implicitWidth: parent.btnSize; implicitHeight: parent.btnSize
                        topLeftRadius: miniFwdM.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: miniFwdM.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        color: miniFwdM.containsMouse ? Theme.withAlpha(Theme.primary, 0.28) : Qt.alpha(Theme.surfaceContainerHighest, 0.72)
                        DIcon { anchors.centerIn: parent; name: "forward_10"; size: 16; color: miniFwdM.containsMouse ? Theme.primary : Theme.surfaceText }
                        MouseArea { id: miniFwdM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(10000) }
                    }
                }
            }

            // Dismiss inspector when clicking outside it
            MouseArea {
                anchors.fill: parent
                enabled: VideoService.inspectorOpen
                visible: enabled
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: VideoService.inspectorOpen = false
            }

            // Thin Drag Handle Strip (when Compositor title bars are off and Window layout === "handle")
            Item {
                id: windowDragHandleStrip
                visible: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle" && !VideoService.uiLocked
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
                    onPositionChanged: {
                        if (!VideoService.uiLocked && !VideoService.galleryMode) {
                            window.showOverlays = true;
                            hideOverlaysTimer.restart();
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
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                }
            }

            // Top Header Bar
            VideoHeaderBar {
                id: headerBar
                windowControls: windowControls
                targetWindow: window
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                opacity: !VideoService.galleryMode && !VideoService.uiLocked && !VideoService.playlistDrawerOpen && (window.showOverlays || VideoService.inspectorOpen) ? 1.0 : 0.0
                visible: opacity > 0
                z: 40

                transform: Translate {
                    y: (!VideoService.galleryMode && !VideoService.uiLocked && (window.showOverlays || VideoService.inspectorOpen)) ? 0 : -headerBar.height
                    Behavior on y { DAnim { duration: 480; easing.bezierCurve: Style.expressiveCurves.standard } }
                }

                HoverHandler {
                    id: headerHover
                }

                Behavior on opacity {
                    DAnim {
                        duration: 280
                        easing.bezierCurve: Style.expressiveCurves.standard
                    }
                }
            }

            // Floating Playlist Pill (Top-Right below header, or top-right in locked mode)
            FloatingActionsPill {
                id: floatingPill
                anchors.top: parent.top
                anchors.topMargin: (VideoService.uiLocked || VideoService.playlistDrawerOpen) ? 16 : (headerBar.height + 12)
                anchors.right: parent.right
                anchors.rightMargin: 16
                readonly property bool shouldShow: !VideoService.galleryMode && VideoService.currentFilePath !== "" && !VideoService.inspectorOpen && !VideoService.playlistDrawerOpen && VideoService.fileList.length > 1 && (VideoService.uiLocked || window.showOverlays)
                opacity: shouldShow ? (VideoService.uiLocked ? (pillHover.hovered ? 1.0 : 0.10) : 1.0) : 0.0
                visible: opacity > 0.01
                z: 90

                Behavior on anchors.topMargin {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                HoverHandler {
                    id: pillHover
                }

                Behavior on opacity {
                    DAnim {
                        duration: 280
                        easing.bezierCurve: Style.expressiveCurves.standard
                    }
                }
            }

            // Bottom Tool Bar
            // Subtitle Overlay (stays above bottomBar when controls are visible)
            Rectangle {
                id: subtitleOverlay
                visible: !VideoService.galleryMode && VideoService.activeSubtitleTrack >= 0 && videoCanvas.subtitleText !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: bottomBar.opacity > 0.01 ? (bottomBar.height + 36) : 36
                width: Math.min(parent.width - 80, subText.implicitWidth + 28)
                height: subText.implicitHeight + 14
                radius: SettingsData.subtitleCornerRadius
                color: SettingsData.subtitleShowContainer ? Qt.alpha(SettingsData.subtitleContainerColor, SettingsData.subtitleContainerOpacity / 100.0) : "transparent"
                z: 10

                Behavior on anchors.bottomMargin {
                    enabled: Theme.animationsEnabled
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                StyledText {
                    id: subText
                    anchors.centerIn: parent
                    width: Math.min(parent.parent.width - 108, implicitWidth)
                    text: videoCanvas.subtitleText
                    font.pixelSize: SettingsData.subtitleFontSize
                    font.weight: Font.Medium
                    color: SettingsData.subtitleTextColor
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
            }

            VideoBottomBar {
                id: bottomBar
                onRequestPlayerFocus: rootContent.forceActiveFocus()
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: !VideoService.galleryMode && !VideoService.uiLocked && window.showOverlays && VideoService.currentFilePath !== "" && !VideoService.inspectorOpen ? 1.0 : 0.0
                visible: opacity > 0
                z: 40

                transform: Translate {
                    y: bottomBar.opacity > 0.01 ? 0 : (bottomBar.height + 32)
                    Behavior on y { DAnim { duration: 480; easing.bezierCurve: Style.expressiveCurves.standard } }
                }

                HoverHandler {
                    id: bottomHover
                }

                Behavior on opacity {
                    DAnim {
                        duration: 280
                        easing.bezierCurve: Style.expressiveCurves.standard
                    }
                }
            }

            // Top-Left Locked Mode Pill (custom segmented group: current speed, locked)
            Rectangle {
                id: lockedStatusPill
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 16
                anchors.leftMargin: 16
                z: 90
                visible: opacity > 0.01
                opacity: (VideoService.uiLocked && !VideoService.galleryMode) ? (lockedPillHover.hovered ? 1.0 : 0.10) : 0.0
                implicitWidth: lockedPillRow.implicitWidth + 8
                implicitHeight: Style.buttonHeightXS + 8
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.3)
                border.width: Style.outlineWidth

                HoverHandler {
                    id: lockedPillHover
                }

                Behavior on opacity {
                    DAnim {
                        duration: Style.shortDuration
                        easing.bezierCurve: Style.expressiveCurves.standard
                    }
                }

                Row {
                    id: lockedPillRow
                    anchors.centerIn: parent
                    spacing: 4
                    readonly property real outerR: Style.buttonHeightXS / 2
                    readonly property real innerR: 6

                    // First segment: Current speed
                    Rectangle {
                        id: lockedSpeedSeg
                        implicitWidth: 72
                        implicitHeight: Style.buttonHeightXS
                        topLeftRadius: lockedPillRow.outerR
                        bottomLeftRadius: lockedPillRow.outerR
                        topRightRadius: lockedSpeedMouse.containsMouse ? lockedPillRow.outerR : lockedPillRow.innerR
                        bottomRightRadius: lockedSpeedMouse.containsMouse ? lockedPillRow.outerR : lockedPillRow.innerR
                        color: lockedSpeedMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                        border.width: 1
                        border.color: lockedSpeedMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                        Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on color { DColorAnim { duration: Style.shortDuration } }
                        Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                        Row {
                            id: lockedSpeedRow
                            anchors.centerIn: parent
                            spacing: 6
                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "speed"
                                size: 15
                                color: lockedSpeedMouse.containsMouse ? Theme.primary : Theme.surfaceText
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: VideoService.playbackRate + "x"
                                color: lockedSpeedMouse.containsMouse ? Theme.primary : Theme.surfaceText
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: lockedSpeedMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                VideoService.playbackRate = 1.0;
                                showInAppToast("Speed: 1x");
                            }
                        }
                        DTooltipHost { target: lockedSpeedSeg; hoverArea: lockedSpeedMouse; text: "Reset Speed to 1x"; side: "bottom" }
                    }

                    // Last segment: Locked / Unlock
                    Rectangle {
                        id: lockedUnlockSeg
                        implicitWidth: lockedUnlockRow.implicitWidth + 16
                        implicitHeight: Style.buttonHeightXS
                        topLeftRadius: lockedUnlockMouse.containsMouse ? lockedPillRow.outerR : lockedPillRow.innerR
                        bottomLeftRadius: lockedUnlockMouse.containsMouse ? lockedPillRow.outerR : lockedPillRow.innerR
                        topRightRadius: lockedPillRow.outerR
                        bottomRightRadius: lockedPillRow.outerR
                        color: Theme.withAlpha(Theme.primary, lockedUnlockMouse.containsMouse ? 0.28 : 0.16)
                        border.width: 1
                        border.color: lockedUnlockMouse.containsMouse ? Theme.primary : Theme.withAlpha(Theme.primary, 0.6)

                        Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on color { DColorAnim { duration: Style.shortDuration } }
                        Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                        Row {
                            id: lockedUnlockRow
                            anchors.centerIn: parent
                            spacing: 6
                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "lock"
                                filled: true
                                size: 15
                                color: Theme.primary
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Locked"
                                color: Theme.primary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: lockedUnlockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                VideoService.toggleLockUI();
                                window.showOverlays = true;
                                hideOverlaysTimer.restart();
                            }
                        }
                        DTooltipHost { target: lockedUnlockSeg; hoverArea: lockedUnlockMouse; text: "Unlock Controls (L)"; side: "bottom" }
                    }
                }
            }

            // Floating Media Inspector
            MediaInspector {
                id: inspector
                anchors.top: parent.top
                anchors.topMargin: Style.spacingM
                anchors.right: parent.right
                anchors.rightMargin: Style.spacingM
                width: Math.min(440, parent.width - 32)
                height: parent.height - (Style.spacingM * 2)
                property real openProgress: VideoService.inspectorOpen ? 1.0 : 0.0
                visible: openProgress > 0
                opacity: openProgress
                z: 95

                transform: Translate {
                    x: (1.0 - inspector.openProgress) * (inspector.width + 32)
                }

                Behavior on openProgress {
                    NumberAnimation {
                        duration: 250
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // Floating Playlist Panel
            MouseArea {
                anchors.fill: parent
                z: 44
                visible: VideoService.playlistDrawerOpen
                onPressed: mouse => {
                    if (mouse.x < playlistDrawer.x || mouse.y < playlistDrawer.y || mouse.y > playlistDrawer.y + playlistDrawer.height) {
                        VideoService.playlistDrawerOpen = false;
                    } else {
                        mouse.accepted = false;
                    }
                }
            }

            PlaylistDrawer {
                id: playlistDrawer
                anchors.top: parent.top
                anchors.topMargin: Style.spacingM
                anchors.right: parent.right
                anchors.rightMargin: Style.spacingM
                width: Math.min(440, parent.width - 32)
                height: parent.height - (Style.spacingM * 2)
                property real openProgress: VideoService.playlistDrawerOpen ? 1.0 : 0.0
                visible: openProgress > 0
                opacity: openProgress
                z: 95

                transform: Translate {
                    x: (1.0 - playlistDrawer.openProgress) * (playlistDrawer.width + 32)
                }

                Behavior on openProgress {
                    NumberAnimation {
                        duration: 250
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // Folder Play Prompt Modal
            FolderPlayPrompt {
                id: folderPlayPrompt
            }
        }
    }

    // YouTube-style keyboard seek pill (visible even when bottom bar is hidden)
    Rectangle {
        id: kbSeekPill
        readonly property real trackX: VideoService.seekTrackWidth > 10 ? VideoService.seekTrackX : 80
        readonly property real trackW: VideoService.seekTrackWidth > 10 ? VideoService.seekTrackWidth : Math.max(1, parent.width - 160)
        readonly property real ratio: VideoService.duration > 0 ? Math.max(0, Math.min(1, VideoService.keyboardSeekTargetMs / VideoService.duration)) : 0
        x: Math.max(16, Math.min(parent.width - width - 16, trackX + ratio * trackW - width / 2))
        anchors.bottom: parent.bottom
        anchors.bottomMargin: (window.showOverlays && !VideoService.uiLocked) ? 116 : 36
        z: 200
        implicitWidth: kbSeekTxt.implicitWidth + 22
        implicitHeight: 28
        radius: 14
        color: Theme.primary
        opacity: (!VideoService.galleryMode && VideoService.keyboardSeekActive && VideoService.keyboardSeekDeltaSec !== 0) ? 1.0 : 0.0
        scale: (!VideoService.galleryMode && VideoService.keyboardSeekActive && VideoService.keyboardSeekDeltaSec !== 0) ? 1.0 : 0.85
        visible: opacity > 0.01
        Behavior on x { DAnim { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { DAnim { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on opacity { DAnim { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on scale { DAnim { duration: 160; easing.type: Easing.OutCubic } }
        StyledText {
            id: kbSeekTxt
            anchors.centerIn: parent
            text: (VideoService.keyboardSeekDeltaSec > 0 ? "+" : "") + VideoService.keyboardSeekDeltaSec + "s"
            font.pixelSize: 13
            font.weight: Font.Bold
            color: Theme.onPrimary || "#ffffff"
        }
    }

    Rectangle {
        id: inAppToastPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 64
        z: 200
        visible: opacity > 0.01
        opacity: window.inAppToastVisible ? 1.0 : 0.0
        scale: window.inAppToastVisible ? 1.0 : 0.94
        implicitWidth: toastRow.implicitWidth + 24
        implicitHeight: 36
        radius: 18
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)
        border.width: 1
        border.color: Theme.outlineMedium ?? Theme.outlineVariant

        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Row {
            id: toastRow
            anchors.centerIn: parent
            spacing: 8
            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "speed"
                size: 16
                color: Theme.primary
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: window.inAppToastText
                color: Theme.surfaceText
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    Popup {
        id: playerContextMenu
        property real anchorX: 0
        property real anchorY: 0
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 12
        width: 240
        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainer, 0.78)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
        }
        contentItem: ColumnLayout {
            spacing: 4
            readonly property real outerR: Theme.cornerRadiusXL
            readonly property real innerR: 4

            Repeater {
                model: [
                    { label: "Use as Video Thumbnail", icon: "image", action: "video_thumb" },
                    { label: "Set As Cover For Playlist", icon: "playlist_play", action: "playlist_thumb" },
                    { label: "Export Frame", icon: "download", action: "export_frame" },
                    { label: "Zoom In", icon: "zoom_in", action: "zoom_in" },
                    { label: "Zoom Out", icon: "zoom_out", action: "zoom_out" },
                    { label: "Reset Zoom", icon: "restart_alt", action: "reset_zoom" },
                    {
                        label: (VideoService.bookmarkStartMs >= 0 && VideoService.bookmarkStartPath === VideoService.currentFilePath)
                            ? ("End Bookmark (" + VideoService.formatTime(VideoService.bookmarkStartMs) + ")")
                            : "Bookmark Section (Start)",
                        icon: (VideoService.bookmarkStartMs >= 0 && VideoService.bookmarkStartPath === VideoService.currentFilePath)
                            ? "bookmark_added"
                            : "bookmark_add",
                        action: "toggle_bookmark"
                    }
                ]
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === 6
                    Layout.fillWidth: true
                    implicitHeight: 38
                    topLeftRadius: pMenuM.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    topRightRadius: pMenuM.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    bottomLeftRadius: pMenuM.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    bottomRightRadius: pMenuM.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    color: pMenuM.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.65) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.35)
                    border.width: 1
                    border.color: pMenuM.containsMouse ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.20)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                        DIcon { name: modelData.icon; size: 18; color: pMenuM.containsMouse ? Theme.primary : Theme.surfaceText }
                        StyledText { text: modelData.label; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; Layout.fillWidth: true }
                    }
                    MouseArea {
                        id: pMenuM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const act = modelData.action;
                            playerContextMenu.close();
                            if (act === "video_thumb") {
                                videoCanvas.grabFrame(res => {
                                    if (res && VideoService.currentFilePath) {
                                        const cacheDir = (StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) || "/tmp").toString().replace(/^file:\/\//, "");
                                        const outPath = cacheDir + "/dankvideo_thumb_" + Date.now() + ".png";
                                        res.saveToFile(outPath);
                                        VideoService.setCustomVideoThumbnail(VideoService.currentFilePath, outPath);
                                        showInAppToast("Video thumbnail updated");
                                    }
                                });
                            } else if (act === "playlist_thumb") {
                                setPlaylistThumbPopup.open();
                            } else if (act === "export_frame") {
                                videoCanvas.grabFrame(res => {
                                    if (res) {
                                        const picDir = (StandardPaths.writableLocation(StandardPaths.PicturesLocation) || "/tmp").toString().replace(/^file:\/\//, "");
                                        const outPath = picDir + "/frame_" + Date.now() + ".png";
                                        res.saveToFile(outPath);
                                        showInAppToast("Frame exported to " + outPath);
                                    }
                                });
                            } else if (act === "zoom_in") {
                                videoCanvas.zoomInAt(playerContextMenu.anchorX, playerContextMenu.anchorY);
                                showInAppToast("Zoom: " + Math.round(videoCanvas.zoomFactor * 100) + "%");
                            } else if (act === "zoom_out") {
                                videoCanvas.zoomOutAt(playerContextMenu.anchorX, playerContextMenu.anchorY);
                                showInAppToast("Zoom: " + Math.round(videoCanvas.zoomFactor * 100) + "%");
                            } else if (act === "reset_zoom") {
                                videoCanvas.resetZoom();
                                showInAppToast("Zoom: 100%");
                            } else if (act === "toggle_bookmark") {
                                const fp = VideoService.currentFilePath;
                                if (!fp) return;
                                if (VideoService.bookmarkStartMs >= 0 && VideoService.bookmarkStartPath === fp) {
                                    saveBookmarkPopup.openFor(fp, VideoService.bookmarkStartMs, VideoService.position);
                                } else {
                                    VideoService.bookmarkStartMs = VideoService.position;
                                    VideoService.bookmarkStartPath = fp;
                                    showInAppToast("Bookmark start set at " + VideoService.formatTime(VideoService.position));
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: saveBookmarkPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 380
        property string targetPath: ""
        property real startMs: 0
        property real endMs: 0
        function openFor(fp, sMs, eMs) {
            targetPath = fp;
            startMs = Math.min(sMs, eMs);
            endMs = Math.max(sMs, eMs);
            const existing = VideoService.getBookmarksForVideo(fp);
            bmNameIn.text = "";
            bmNameIn.placeholderText = "Section " + (existing.length + 1);
            open();
            bmNameIn.forceActiveFocus();
        }
        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.outlineVariant
        }
        contentItem: ColumnLayout {
            spacing: Theme.spacingM
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                DIcon { name: "bookmark_add"; size: 20; color: Theme.primary }
                StyledText { text: "Save Bookmark Section"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Bold; color: Theme.surfaceText; Layout.fillWidth: true }
            }
            StyledText {
                text: VideoService.formatTimeMs(saveBookmarkPopup.startMs) + " → " + VideoService.formatTimeMs(saveBookmarkPopup.endMs)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primary
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Theme.surfaceContainerLow
                border.width: 1
                border.color: bmNameIn.activeFocus ? Theme.primary : Theme.outlineVariant
                TextInput {
                    id: bmNameIn
                    property string placeholderText: "Section 1"
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeSmall
                    selectByMouse: true
                    onAccepted: {
                        const saved = VideoService.addBookmark(saveBookmarkPopup.targetPath, bmNameIn.text, saveBookmarkPopup.startMs, saveBookmarkPopup.endMs);
                        showInAppToast("Saved bookmark: " + saved);
                        saveBookmarkPopup.close();
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bmNameIn.placeholderText
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                        visible: bmNameIn.text === ""
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36
                    topLeftRadius: 18; bottomLeftRadius: 18
                    topRightRadius: bmCanM.containsMouse ? 18 : 6; bottomRightRadius: bmCanM.containsMouse ? 18 : 6
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: bmCanM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow
                    border.width: 1; border.color: Theme.outlineVariant
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: bmCanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            VideoService.bookmarkStartMs = -1;
                            VideoService.bookmarkStartPath = "";
                            saveBookmarkPopup.close();
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36
                    topLeftRadius: bmSavM.containsMouse ? 18 : 6; bottomLeftRadius: bmSavM.containsMouse ? 18 : 6
                    topRightRadius: 18; bottomRightRadius: 18
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: bmSavM.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "check"; size: 16; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Save"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: bmSavM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const saved = VideoService.addBookmark(saveBookmarkPopup.targetPath, bmNameIn.text, saveBookmarkPopup.startMs, saveBookmarkPopup.endMs);
                            showInAppToast("Saved bookmark: " + saved);
                            saveBookmarkPopup.close();
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: setPlaylistThumbPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 440
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.92); border.width: 1; border.color: Theme.withAlpha(Theme.outlineVariant, 0.4) }
        contentItem: ColumnLayout {
            spacing: 14
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                DIcon { name: "playlist_play"; size: 22; color: Theme.primary }
                StyledText { Layout.fillWidth: true; text: "Set As Cover For Playlist"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: count === 0 ? 160 : Math.min(280, count * 58)
                clip: true; spacing: 2
                model: Object.keys(VideoService.customPlaylists).filter(k => (VideoService.customPlaylists[k] || []).indexOf(VideoService.currentFilePath) !== -1)

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.spacingS
                    visible: parent.count === 0

                    DIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "playlist_remove"
                        size: 42
                        color: Theme.surfaceVariantText
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "This Is Not Part Of Any Playlist"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === ListView.view.count - 1
                    readonly property real pillR: height / 2
                    readonly property string thumb: (SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[modelData]) ? SettingsData.customPlaylistThumbnails[modelData] : ""
                    width: ListView.view.width; height: 56
                    topLeftRadius: plThM.containsMouse ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    topRightRadius: plThM.containsMouse ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    bottomLeftRadius: plThM.containsMouse ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                    bottomRightRadius: plThM.containsMouse ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                    color: plThM.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55)
                    border.width: 1; border.color: plThM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider)
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 12
                        ClippingRectangle {
                            width: 52; height: 34; radius: 8
                            color: Theme.surfaceContainer
                            Image { anchors.fill: parent; source: thumb ? ("file://" + thumb) : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: thumb !== "" }
                            DIcon { anchors.centerIn: parent; name: "playlist_play"; size: 18; color: Theme.surfaceVariantText; visible: thumb === "" }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            StyledText { Layout.fillWidth: true; text: modelData; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; elide: Text.ElideRight }
                            StyledText { text: ((VideoService.customPlaylists[modelData] || []).length) + " videos"; font.pixelSize: 11; color: Theme.surfaceVariantText }
                        }
                    }
                    MouseArea {
                        id: plThM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            videoCanvas.grabFrame(res => {
                                if (res) {
                                    const cacheDir = (StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) || "/tmp").toString().replace(/^file:\/\//, "");
                                    const outPath = cacheDir + "/dankvideo_plthumb_" + Date.now() + ".png";
                                    res.saveToFile(outPath);
                                    VideoService.setCustomPlaylistThumbnail(modelData, outPath);
                                    showInAppToast("Playlist thumbnail set for " + modelData);
                                }
                            });
                            setPlaylistThumbPopup.close();
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: sessionRestorePopup
        parent: Overlay.overlay
        anchors.centerIn: Overlay.overlay
        width: 360
        modal: true
        focus: true
        padding: 20
        background: Rectangle {
            color: Theme.surfaceContainer
            radius: Theme.cornerRadiusL ?? 16
            border.width: 1
            border.color: Theme.outlineVariant
        }
        contentItem: ColumnLayout {
            spacing: 14
            RowLayout {
                spacing: 10
                DIcon { name: "history"; size: 22; color: Theme.primary }
                StyledText {
                    Layout.fillWidth: true
                    text: "Restore Last Session?"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }
            }
            StyledText {
                Layout.fillWidth: true
                text: "Resume your last played video, queue, or playlist?"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                readonly property real outerR: 18
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: dismissSessM.containsMouse ? parent.outerR : parent.innerR
                    bottomRightRadius: dismissSessM.containsMouse ? parent.outerR : parent.innerR
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: dismissSessM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: dismissSessM.containsMouse ? Theme.outline : Theme.outlineVariant
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.surfaceText }
                        StyledText { text: "Dismiss"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText }
                    }
                    MouseArea { id: dismissSessM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sessionRestorePopup.close() }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    topLeftRadius: resumeSessM.containsMouse ? parent.outerR : parent.innerR
                    bottomLeftRadius: resumeSessM.containsMouse ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: resumeSessM.containsMouse ? Qt.lighter(Theme.primary, 1.1) : Theme.primary
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "play_arrow"; size: 16; color: Theme.onPrimary }
                        StyledText { text: "Resume"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.onPrimary }
                    }
                    MouseArea {
                        id: resumeSessM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            sessionRestorePopup.close();
                            VideoService.restoreLastSession("paused_mini");
                        }
                    }
                }
            }
        }
    }

    FileBrowserModal {
        id: openCoverImageModal
        property string targetPlaylist: ""
        browserTitle: "Select Cover Image"
        browserIcon: "image"
        parentModal: window
        fileExtensions: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif"]
        onFileSelected: path => {
            if (path && targetPlaylist) {
                VideoService.setCustomPlaylistThumbnail(targetPlaylist, path);
            }
            close();
        }
    }

    FileBrowserModal {
        id: openVideoModal
        browserTitle: "Open Video"
        browserIcon: "video_library"
        parentModal: window
        fileExtensions: [
            "*.mp4", "*.mkv", "*.webm", "*.mov", "*.avi",
            "*.flv", "*.wmv", "*.ogg", "*.m4v", "*.ts", "*.m2ts"
        ]
        revealPath: VideoService.currentFilePath || ""
        onFileSelected: path => {
            VideoService.loadDirectoryFor(path);
            close();
        }
    }

    FileBrowserModal {
        id: openSubtitleModal
        browserTitle: "Select Subtitle"
        browserIcon: "subtitles"
        parentModal: window
        fileExtensions: ["*.srt", "*.vtt", "*.ass", "*.ssa", "*.sub"]
        revealPath: VideoService.currentFilePath || ""
        onFileSelected: path => {
            VideoService.loadExternalSubtitle(path);
            close();
        }
    }

    FileBrowserModal {
        id: addFolderModal
        folderMode: true
        browserTitle: "Add Video Folder"
        browserIcon: "create_new_folder"
        parentModal: window
        onFileSelected: path => {
            VideoService.addWatchedFolder(path);
            close();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: !VideoService.galleryMode && (VideoService.uiLocked || VideoService.inspectorOpen || VideoService.playlistDrawerOpen || VideoService.isFullscreen)
        onActivated: {
            if (VideoService.uiLocked) {
                VideoService.uiLocked = false;
                window.showOverlays = true;
                hideOverlaysTimer.restart();
            } else if (VideoService.inspectorOpen) {
                VideoService.inspectorOpen = false;
            } else if (VideoService.playlistDrawerOpen) {
                VideoService.playlistDrawerOpen = false;
            } else if (VideoService.isFullscreen) {
                windowControls.tryToggleMaximize();
            }
        }
    }

    Shortcut {
        sequence: "Space"
        enabled: !VideoService.galleryMode
        onActivated: VideoService.togglePlay()
    }

    Connections {
        target: VideoService
        function onUiLockedChanged() {
            rootContent.forceActiveFocus();
        }
        function onInspectorOpenChanged() {
            rootContent.forceActiveFocus();
        }
        function onPlaylistDrawerOpenChanged() {
            rootContent.forceActiveFocus();
        }
        function onIsPlayingChanged() {
            rootContent.forceActiveFocus();
        }
        function onPlaybackRateChanged() {
            rootContent.forceActiveFocus();
        }
        function onOpenFileDialogRequested() {
            openVideoModal.revealPath = VideoService.currentFilePath || "";
            openVideoModal.open();
        }
        function onOpenSubtitleDialogRequested() {
            openSubtitleModal.revealPath = VideoService.currentFilePath || "";
            openSubtitleModal.open();
        }
        function onOpenCoverImageDialogRequested(playlistName) {
            openCoverImageModal.targetPlaylist = playlistName || "";
            openCoverImageModal.open();
        }
        function onSessionRestorePromptRequested() {
            sessionRestorePopup.open();
        }
        function onOpenAddFolderDialogRequested() {
            addFolderModal.open();
        }
    }
}
