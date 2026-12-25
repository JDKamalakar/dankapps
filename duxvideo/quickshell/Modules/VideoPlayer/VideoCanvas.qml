import QtQuick
import QtQuick.Layouts
import QtMultimedia
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root
    readonly property string subtitleText: videoOutput.videoSink && videoOutput.videoSink.subtitleText ? videoOutput.videoSink.subtitleText : ""
    ShaderEffectSource {
        id: frameGrabSource
        opacity: 0.001
        z: -100
        width: Math.max(1, Math.round(videoOutput.contentRect.width))
        height: Math.max(1, Math.round(videoOutput.contentRect.height))
        sourceItem: videoOutput
        sourceRect: videoOutput.contentRect
        live: false
    }
    function grabFrame(cb) {
        if (videoOutput.contentRect.width > 0 && videoOutput.contentRect.height > 0) {
            frameGrabSource.scheduleUpdate();
            frameGrabSource.grabToImage(cb);
        } else {
            videoOutput.grabToImage(cb);
        }
    }

    clip: true

    readonly property string source: VideoService.currentFilePath ? ("file://" + VideoService.currentFilePath.split("/").map(encodeURIComponent).join("/")) : ""
    readonly property bool hasVideo: VideoService.currentFilePath !== ""

    DropArea {
        anchors.fill: parent
        onDropped: drop => {
            if (drop.hasUrls && drop.urls.length > 0) {
                let urlStr = drop.urls[0].toString();
                if (urlStr.startsWith("file://")) {
                    urlStr = decodeURIComponent(urlStr.substring(7));
                }
                if (urlStr) {
                    VideoService.loadDirectoryFor(urlStr);
                    drop.acceptProposedAction();
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
    }

    readonly property alias videoOutputItem: videoOutput
    property var pipVideoOutput: null
    property real zoomFactor: 1.0
    property real zoomPanX: 0.0
    property real zoomPanY: 0.0
    property bool _suppressZoomSave: false
    Behavior on zoomFactor { enabled: !root._suppressZoomSave; DAnim { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on zoomPanX { enabled: !root._suppressZoomSave; DAnim { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on zoomPanY { enabled: !root._suppressZoomSave; DAnim { duration: 160; easing.type: Easing.OutCubic } }
    function saveZoomForCurrent() {
        const fp = VideoService.currentFilePath;
        if (!fp) return;
        const next = Object.assign({}, SettingsData.videoZoomLevels || {});
        if (Math.abs(root.zoomFactor - 1.0) < 0.001) {
            delete next[fp];
        } else {
            next[fp] = { z: root.zoomFactor, x: root.zoomPanX, y: root.zoomPanY };
        }
        SettingsData.videoZoomLevels = next;
    }
    function loadZoomForCurrent() {
        const fp = VideoService.currentFilePath;
        const saved = (fp && SettingsData.videoZoomLevels) ? SettingsData.videoZoomLevels[fp] : null;
        root._suppressZoomSave = true;
        if (saved && typeof saved === "object" && saved.z) {
            root.zoomFactor = Math.max(0.5, Math.min(4.0, saved.z));
            root.zoomPanX = saved.x || 0;
            root.zoomPanY = saved.y || 0;
        } else {
            root.zoomFactor = 1.0;
            root.zoomPanX = 0.0;
            root.zoomPanY = 0.0;
        }
        root._suppressZoomSave = false;
    }
    function setZoomAt(newZ, px, py) {
        newZ = Math.max(0.5, Math.min(4.0, Math.round(newZ * 100) / 100));
        const oldZ = root.zoomFactor;
        if (newZ === oldZ) return;
        if (newZ <= 1.0) {
            root.zoomPanX = root.width * (1.0 - newZ) / 2.0;
            root.zoomPanY = root.height * (1.0 - newZ) / 2.0;
        } else {
            const k = newZ / oldZ;
            const nextX = px - (px - root.zoomPanX) * k;
            const nextY = py - (py - root.zoomPanY) * k;
            const clamped = clampPan(nextX, nextY, newZ);
            root.zoomPanX = clamped.x;
            root.zoomPanY = clamped.y;
        }
        root.zoomFactor = newZ;
        saveZoomForCurrent();
    }
    function zoomInAt(px, py) { setZoomAt(root.zoomFactor + 0.25, px, py); }
    function zoomOutAt(px, py) { setZoomAt(root.zoomFactor - 0.25, px, py); }
    function zoomIn() { zoomInAt(root.width / 2, root.height / 2); }
    function zoomOut() { zoomOutAt(root.width / 2, root.height / 2); }
    function resetZoom() {
        root.zoomFactor = 1.0;
        root.zoomPanX = 0.0;
        root.zoomPanY = 0.0;
        saveZoomForCurrent();
    }
    function clampPan(tx, ty, z) {
        const cr = videoOutput.contentRect;
        const cx = (cr && cr.width > 0) ? cr.x : 0;
        const cy = (cr && cr.height > 0) ? cr.y : 0;
        const cw = (cr && cr.width > 0) ? cr.width : root.width;
        const ch = (cr && cr.height > 0) ? cr.height : root.height;
        const scaledW = cw * z;
        const scaledH = ch * z;
        let outX = (root.width - scaledW) / 2.0 - cx * z;
        let outY = (root.height - scaledH) / 2.0 - cy * z;
        if (scaledW > root.width) {
            const minX = root.width - (cx + cw) * z;
            const maxX = -cx * z;
            outX = Math.max(minX, Math.min(maxX, tx));
        }
        if (scaledH > root.height) {
            const minY = root.height - (cy + ch) * z;
            const maxY = -cy * z;
            outY = Math.max(minY, Math.min(maxY, ty));
        }
        return { x: outX, y: outY };
    }
    function panBy(dx, dy) {
        if (root.zoomFactor <= 1.0) return;
        const clamped = clampPan(root.zoomPanX + dx, root.zoomPanY + dy, root.zoomFactor);
        root.zoomPanX = clamped.x;
        root.zoomPanY = clamped.y;
        saveZoomForCurrent();
    }
    Component.onCompleted: loadZoomForCurrent()
    Connections {
        target: VideoService
        function onCurrentFilePathChanged() {
            root.loadZoomForCurrent();
        }
    }

    MediaPlayer {
        id: player
        videoOutput: (VideoService.pipMode && root.pipVideoOutput) ? root.pipVideoOutput : videoOutput
        source: root.source
        audioOutput: AudioOutput {
            volume: VideoService.volume
            muted: VideoService.isMuted
        }
        playbackRate: VideoService.playbackRate

        onErrorOccurred: (error, errorString) => {
            console.error("MediaPlayer error:", error, errorString);
            VideoService.showToast("Media error: " + errorString, true);
        }

        onPositionChanged: {
            if (!scrubbing) {
                VideoService.position = position;
            }
        }

        onDurationChanged: {
            VideoService.duration = duration;
        }

        onPlaybackStateChanged: {
            VideoService.isPlaying = (playbackState === MediaPlayer.PlayingState);
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia) {
                const bm = VideoService.activeBookmarkRange;
                if (bm && bm.path === VideoService.currentFilePath) {
                    player.setPosition(bm.startMs || 0);
                    if (VideoService.isPlaying && player.playbackState !== MediaPlayer.PlayingState) {
                        player.play();
                    }
                    return;
                }
                const st = VideoService.getSavedVideoState(VideoService.currentFilePath);
                if (st) {
                    if (st.position > 0 && (player.duration <= 0 || st.position < player.duration - 2000)) {
                        player.setPosition(st.position);
                    }
                    const savedAudio = st.audioTrack;
                    const savedSub = st.subtitleTrack;
                    Qt.callLater(() => {
                        if (savedAudio !== undefined) VideoService.activeAudioTrack = savedAudio;
                        if (savedSub !== undefined) VideoService.activeSubtitleTrack = savedSub;
                    });
                    if (st.playbackRate > 0) VideoService.playbackRate = st.playbackRate;
                    if (typeof st.audioTrack === "number" && st.audioTrack >= 0) player.activeAudioTrack = st.audioTrack;
                    if (typeof st.subtitleTrack === "number") player.activeSubtitleTrack = st.subtitleTrack;
                }
                if (VideoService.isPlaying && player.playbackState !== MediaPlayer.PlayingState) {
                    player.play();
                }
            } else if (mediaStatus === MediaPlayer.EndOfMedia) {
                if (VideoService.playlistLoopMode === 2) {
                    player.setPosition(0);
                    player.play();
                } else if (VideoService.fileList.length > 1) {
                    if (VideoService.currentIndex + 1 < VideoService.fileList.length) {
                        VideoService.nextVideo();
                    } else if (VideoService.playlistLoopMode === 1) {
                        VideoService.currentIndex = 0;
                        VideoService.isPlaying = true;
                    }
                } else if (VideoService.playlistLoopMode !== 0) {
                    player.setPosition(0);
                    player.play();
                }
            }
        }
        function formatTrackLabel(md, fallbackPrefix, idx) {
            const title = (md && md.stringValue) ? (md.stringValue(MediaMetaData.Title) || "").trim() : "";
            const langRaw = (md && md.stringValue) ? (md.stringValue(MediaMetaData.Language) || "").trim() : "";
            const langMap = {
                "en": "English", "eng": "English",
                "ja": "Japanese", "jpn": "Japanese",
                "hi": "Hindi", "hin": "Hindi",
                "es": "Spanish", "spa": "Spanish",
                "fr": "French", "fra": "French", "fre": "French",
                "de": "German", "deu": "German", "ger": "German",
                "it": "Italian", "ita": "Italian",
                "pt": "Portuguese", "por": "Portuguese",
                "ru": "Russian", "rus": "Russian",
                "ko": "Korean", "kor": "Korean",
                "zh": "Chinese", "zho": "Chinese", "chi": "Chinese",
                "ar": "Arabic", "ara": "Arabic",
                "ta": "Tamil", "tam": "Tamil",
                "te": "Telugu", "tel": "Telugu",
                "ml": "Malayalam", "mal": "Malayalam",
                "bn": "Bengali", "ben": "Bengali",
                "pa": "Punjabi", "pan": "Punjabi",
                "mr": "Marathi", "mar": "Marathi",
                "gu": "Gujarati", "guj": "Gujarati",
                "ur": "Urdu", "urd": "Urdu",
                "th": "Thai", "tha": "Thai",
                "vi": "Vietnamese", "vie": "Vietnamese",
                "id": "Indonesian", "ind": "Indonesian",
                "tr": "Turkish", "tur": "Turkish",
                "pl": "Polish", "pol": "Polish",
                "nl": "Dutch", "nld": "Dutch", "dut": "Dutch",
                "sv": "Swedish", "swe": "Swedish"
            };
            const lrLow = langRaw.toLowerCase();
            let langName = langMap[lrLow] || langRaw;
            if (langName && langName.toLowerCase() === "unknown") langName = "";
            if (title && langName) {
                const tl = title.toLowerCase();
                const ln = langName.toLowerCase();
                if (tl.indexOf(ln) !== -1 || (lrLow.length >= 2 && tl.indexOf(lrLow) !== -1)) {
                    return title;
                }
                return title + " (" + langName + ")";
            }
            if (title) return title;
            if (langName) return langName;
            return fallbackPrefix + " " + (idx + 1);
        }
        onAudioTracksChanged: {
            const list = [];
            for (let i = 0; i < audioTracks.length; i++) {
                list.push({ index: i, label: formatTrackLabel(audioTracks[i], "Track", i) });
            }
            VideoService.audioTracks = list;
        }
        onActiveAudioTrackChanged: VideoService.activeAudioTrack = activeAudioTrack
        onSubtitleTracksChanged: {
            const list = [];
            for (let i = 0; i < subtitleTracks.length; i++) {
                list.push({ index: i, label: formatTrackLabel(subtitleTracks[i], "Subtitle", i) });
            }
            VideoService.subtitleTracks = list;
        }
        onActiveSubtitleTrackChanged: VideoService.activeSubtitleTrack = activeSubtitleTrack

        Component.onCompleted: {
            if (root.hasVideo && !VideoService.folderPlayPromptOpen) {
                player.play();
            }
        }
    }

    property bool scrubbing: false

    Connections {
        target: VideoService
        function onRequestAudioTrack(idx) {
            player.activeAudioTrack = idx;
        }
        function onRequestSubtitleTrack(idx) {
            player.activeSubtitleTrack = idx;
        }
        function onIsPlayingChanged() {
            if (VideoService.isPlaying && player.playbackState !== MediaPlayer.PlayingState) {
                player.play();
            } else if (!VideoService.isPlaying && player.playbackState === MediaPlayer.PlayingState) {
                player.pause();
            }
        }
        function onPositionChanged() {
            if (Math.abs(player.position - VideoService.position) > 1000) {
                player.setPosition(VideoService.position);
            }
        }
        function onCurrentFilePathChanged() {
            if (root.hasVideo && !VideoService.folderPlayPromptOpen) {
                player.play();
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.hasVideo

        ClippingRectangle {
            id: videoClipRect
            readonly property real crX: videoOutput.contentRect.width > 0 ? videoOutput.contentRect.x : 0
            readonly property real crY: videoOutput.contentRect.height > 0 ? videoOutput.contentRect.y : 0
            readonly property real crW: videoOutput.contentRect.width > 0 ? videoOutput.contentRect.width : parent.width
            readonly property real crH: videoOutput.contentRect.height > 0 ? videoOutput.contentRect.height : parent.height
            readonly property real sLeft: crX * root.zoomFactor + root.zoomPanX
            readonly property real sTop: crY * root.zoomFactor + root.zoomPanY
            readonly property real sRight: (crX + crW) * root.zoomFactor + root.zoomPanX
            readonly property real sBottom: (crY + crH) * root.zoomFactor + root.zoomPanY
            x: Math.max(0, Math.min(parent.width, sLeft))
            y: Math.max(0, Math.min(parent.height, sTop))
            width: Math.max(0, Math.min(parent.width, sRight) - x)
            height: Math.max(0, Math.min(parent.height, sBottom) - y)
            color: "transparent"
            radius: SettingsData.videoPlayerRoundedCorners
                ? Math.max(8, Math.round(Math.min(width, height) / 48))
                : 0

            VideoOutput {
                id: videoOutput
                readonly property string fitModeId: (VideoService.miniPlayerMode || VideoService.pipMode) ? "fit" : (VideoService.videoFitMode || "fit")
                readonly property real natW: sourceRect.width > 0 ? sourceRect.width : (contentRect.width > 0 ? contentRect.width : root.width)
                readonly property real natH: sourceRect.height > 0 ? sourceRect.height : (contentRect.height > 0 ? contentRect.height : root.height)
                readonly property real natRatio: natH > 0 ? (natW / natH) : (16.0 / 9.0)
                readonly property real targetW: {
                    if (fitModeId === "original") return natW;
                    if (fitModeId === "fit_height") return root.height * natRatio;
                    if (fitModeId === "fit_width") return root.width;
                    if (fitModeId === "4:3") return Math.min(root.width, root.height * (4.0 / 3.0));
                    if (fitModeId === "16:9") return Math.min(root.width, root.height * (16.0 / 9.0));
                    return root.width;
                }
                readonly property real targetH: {
                    if (fitModeId === "original") return natH;
                    if (fitModeId === "fit_height") return root.height;
                    if (fitModeId === "fit_width") return root.width / natRatio;
                    if (fitModeId === "4:3") return Math.min(root.height, root.width * (3.0 / 4.0));
                    if (fitModeId === "16:9") return Math.min(root.height, root.width * (9.0 / 16.0));
                    return root.height;
                }
                x: (root.width - width) / 2.0 - videoClipRect.x
                y: (root.height - height) / 2.0 - videoClipRect.y
                width: targetW
                height: targetH
                fillMode: {
                    if (fitModeId === "fill" || fitModeId === "4:3" || fitModeId === "16:9") return VideoOutput.Stretch;
                    if (fitModeId === "fit_height" || fitModeId === "fit_width") return VideoOutput.PreserveAspectCrop;
                    return VideoOutput.PreserveAspectFit;
                }
                Behavior on width { DAnim { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on height { DAnim { duration: 240; easing.type: Easing.OutCubic } }
                transform: [
                    Scale { xScale: root.zoomFactor; yScale: root.zoomFactor; origin.x: 0; origin.y: 0 },
                    Translate { x: root.zoomPanX; y: root.zoomPanY }
                ]
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        visible: root.hasVideo
        onClicked: {
            VideoService.togglePlay();
        }
        onDoubleClicked: {
            if (targetWindow) {
                windowControls.tryToggleMaximize();
            }
        }
    }

    // Empty State Browser View
    Item {
        id: emptyState
        anchors.fill: parent
        visible: !root.hasVideo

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
                    name: "video_library"
                    size: 44
                    color: Theme.primary
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No Video Open"
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Drag and drop a video here, or browse files"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }
            }

            DButton {
                Layout.alignment: Qt.AlignHCenter
                text: "Open Video (O)"
                iconName: "folder_open"
                onClicked: VideoService.openFileDialog()
            }
        }
    }
}
