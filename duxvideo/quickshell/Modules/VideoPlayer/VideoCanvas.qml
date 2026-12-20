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
        onAudioTracksChanged: {
            const list = [];
            for (let i = 0; i < audioTracks.length; i++) {
                const md = audioTracks[i];
                const title = md && md.stringValue ? (md.stringValue(MediaMetaData.Title) || md.stringValue(MediaMetaData.Language) || "") : "";
                list.push({ index: i, label: title || ("Track " + (i + 1)) });
            }
            VideoService.audioTracks = list;
        }
        onActiveAudioTrackChanged: VideoService.activeAudioTrack = activeAudioTrack
        onSubtitleTracksChanged: {
            const list = [];
            for (let i = 0; i < subtitleTracks.length; i++) {
                const md = subtitleTracks[i];
                const title = md && md.stringValue ? (md.stringValue(MediaMetaData.Title) || md.stringValue(MediaMetaData.Language) || "") : "";
                list.push({ index: i, label: title || ("Subtitle " + (i + 1)) });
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
            x: videoOutput.contentRect.width > 0 ? videoOutput.contentRect.x : 0
            y: videoOutput.contentRect.height > 0 ? videoOutput.contentRect.y : 0
            width: videoOutput.contentRect.width > 0 ? videoOutput.contentRect.width : parent.width
            height: videoOutput.contentRect.height > 0 ? videoOutput.contentRect.height : parent.height
            color: "transparent"
            radius: SettingsData.videoPlayerRoundedCorners
                ? Math.max(8, Math.round(Math.min(width, height) / 48))
                : 0

            VideoOutput {
                id: videoOutput
                x: -videoClipRect.x
                y: -videoClipRect.y
                width: root.width
                height: root.height
                fillMode: VideoOutput.PreserveAspectFit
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
