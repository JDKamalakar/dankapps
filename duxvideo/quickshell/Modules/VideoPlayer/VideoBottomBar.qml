import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Rectangle {
    id: root
    signal requestPlayerFocus()
    property alias speedMenuOpen: speedDropdown.menuOpen
    readonly property bool anyMenuOpen: speedDropdown.menuOpen || audioDropdown.menuOpen || subtitleDropdown.menuOpen
    function closeAllMenus() {
        speedDropdown.menuOpen = false;
        audioDropdown.menuOpen = false;
        subtitleDropdown.menuOpen = false;
    }

    onVisibleChanged: {
        if (!visible && speedDropdown.menuOpen) {
            speedDropdown.menuOpen = false;
        }
    }

    // Block clicks from passing through the video controls bar to VideoCanvas
    MouseArea {
        anchors.fill: parent
    }

    // Density layout: adjust controls width to cover almost entire width of the screen, proportional to density
    readonly property real densityScale: Theme.densityLevel < 0 ? 0.85 : (Theme.densityLevel > 0 ? 1.15 : 1.0)
    readonly property real basePadH: 20 + Theme.densityStepS * 2
    readonly property real basePadV: 10 + Theme.densityStepS

    // Density layout width:
    // spacious: parent.width - 48 (covers screen almost completely)
    // comfortable: Math.min(parent.width - 48, Math.max(760, parent.width * 0.88))
    // compact: Math.min(parent.width - 48, Math.max(620, parent.width * 0.72))
    // dense: Math.min(parent.width - 48, 560)
    readonly property real controlsWidth: {
        const fullW = parent.width - 48;
        switch (SettingsData.density) {
        case "spacious": return fullW;
        case "compact": return Math.min(fullW, Math.max(620, parent.width * 0.72));
        case "dense": return Math.min(fullW, 560);
        default: return Math.min(fullW, Math.max(760, parent.width * 0.88));
        }
    }

    height: Math.round(104 * densityScale)
    width: Math.max(380, controlsWidth)
    radius: Style.cornerRadiusXL
    color: Theme.foregroundColor(Theme.surfaceContainerHigh, true)
    border.color: M3E.stroke(Style.outlineVariant, M3E.strokeCard)
    border.width: 1

    Behavior on width {
        DAnim {
            duration: Style.shortDuration
            easing.bezierCurve: Style.expressiveCurves.standard
        }
    }

    ElevationShadow {
        anchors.fill: parent
        z: -1
        targetRadius: parent.radius
        targetColor: parent.color
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: root.basePadV + 2
        anchors.bottomMargin: root.basePadV
        anchors.leftMargin: root.basePadH
        anchors.rightMargin: root.basePadH
        spacing: 8 + Theme.densityStepXS

        // Scrubber / Seek Bar (M3WaveProgress without dot)
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                implicitWidth: posTimeText.implicitWidth + 20
                implicitHeight: 26
                radius: 13
                color: Theme.surfaceContainerHighest
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
                Layout.alignment: Qt.AlignVCenter

                StyledText {
                    id: posTimeText
                    anchors.centerIn: parent
                    text: VideoService.formatTime(VideoService.position)
                    font.family: Theme.monoFontFamily
                    font.pixelSize: Style.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }
            }

            Item {
                id: trackArea
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                height: 36
                readonly property bool showSlider: trackHover.hovered || seekSlider.pressed || seekSlider.visualFocus
                property bool isScrubbing: false
                Timer {
                    id: scrubHideTimer
                    interval: 600
                    repeat: false
                    onTriggered: trackArea.isScrubbing = false
                }
                function _syncTrackGeom() {
                    const pt = mapToItem(null, 0, 0);
                    VideoService.seekTrackX = pt.x;
                    VideoService.seekTrackWidth = width;
                }
                onXChanged: _syncTrackGeom()
                onWidthChanged: _syncTrackGeom()
                Component.onCompleted: Qt.callLater(_syncTrackGeom)

                HoverHandler {
                    id: trackHover
                }

                M3WaveProgress {
                    id: waveProgress
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    opacity: trackArea.showSlider ? 0.0 : 1.0
                    scale: trackArea.showSlider ? 0.94 : 1.0
                    visible: opacity > 0.01
                    value: VideoService.duration > 0 ? Math.max(0, Math.min(1, VideoService.position / VideoService.duration)) : 0
                    isPlaying: VideoService.isPlaying
                    lineWidth: 3.0
                    wavelength: 22
                    amp: 2.2
                    fillColor: Theme.primary
                    playheadColor: Theme.primary
                    trackColor: Theme.surfaceContainerHighest
                    actualProgressColor: Theme.withAlpha(Theme.primary, 0.40)

                    Behavior on opacity {
                        DAnim {
                            duration: 280
                            easing.bezierCurve: Style.expressiveCurves.standard
                        }
                    }
                    Behavior on scale {
                        DAnim {
                            duration: 280
                            easing.bezierCurve: Style.expressiveCurves.standard
                        }
                    }
                }

                DSlider {
                    id: seekSlider
                    anchors.fill: parent
                    enabled: trackArea.showSlider
                    opacity: trackArea.showSlider ? 1.0 : 0.0
                    scale: trackArea.showSlider ? 1.0 : 0.92
                    visible: opacity > 0.01
                    minimum: 0
                    maximum: 1000
                    value: VideoService.duration > 0 ? Math.round(Math.max(0, Math.min(1, VideoService.position / VideoService.duration)) * 1000) : 0
                    size: "s"
                    showValue: false
                    fillColor: Theme.primary
                    trackColor: Theme.surfaceContainerHighest
                    onSliderValueChanged: newValue => {
                        if (VideoService.duration > 0) {
                            VideoService.position = (newValue / 1000) * VideoService.duration;
                        }
                        trackArea.isScrubbing = true;
                        scrubHideTimer.restart();
                        root.requestPlayerFocus();
                    }

                    Behavior on opacity {
                        DAnim {
                            duration: 280
                            easing.bezierCurve: Style.expressiveCurves.standard
                        }
                    }
                    Behavior on scale {
                        DAnim {
                            duration: 280
                            easing.bezierCurve: Style.expressiveCurves.standard
                        }
                    }
                }

                // Time preview pill shown above the handle while dragging the seekbar
                Rectangle {
                    id: dragTimePill
                    readonly property real ratio: VideoService.duration > 0 ? Math.max(0, Math.min(1, VideoService.position / VideoService.duration)) : 0
                    x: Math.max(0, Math.min(parent.width - width, ratio * parent.width - width / 2))
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 6
                    z: 10
                    implicitWidth: dragTimeTxt.implicitWidth + 16
                    implicitHeight: 24
                    radius: 12
                    color: Theme.primary
                    opacity: (trackArea.isScrubbing || seekSlider.pressed) ? 1.0 : 0.0
                    scale: (trackArea.isScrubbing || seekSlider.pressed) ? 1.0 : 0.88
                    visible: opacity > 0.01
                    Behavior on opacity { DAnim { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on scale { DAnim { duration: 140; easing.type: Easing.OutCubic } }
                    StyledText {
                        id: dragTimeTxt
                        anchors.centerIn: parent
                        text: VideoService.formatTime(VideoService.position)
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: Theme.onPrimary || "#ffffff"
                    }
                }

                // Bookmark section markers aligned vertically behind the seekbar
                Item {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 14
                    z: trackArea.showSlider ? 5 : -1
                    visible: VideoService.duration > 0

                    Repeater {
                        model: VideoService.getBookmarksForVideo(VideoService.currentFilePath)
                        delegate: Rectangle {
                            id: bmSeg
                            required property var modelData
                            readonly property real dur: Math.max(1, VideoService.duration)
                            readonly property real startRatio: Math.max(0, Math.min(1, (modelData.startMs || 0) / dur))
                            readonly property real endRatio: Math.max(startRatio, Math.min(1, (modelData.endMs || 0) / dur))
                            x: startRatio * parent.width
                            width: Math.max(6, (endRatio - startRatio) * parent.width)
                            height: bmSegM.containsMouse ? 14 : 10
                            anchors.verticalCenter: parent.verticalCenter
                            radius: height / 2
                            color: bmSegM.containsMouse ? Theme.withAlpha(Theme.tertiary || Theme.primary, 0.90) : Theme.withAlpha(Theme.tertiary || Theme.primary, 0.68)
                            Behavior on height { DAnim { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }

                            MouseArea {
                                id: bmSegM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    VideoService.playBookmark(VideoService.currentFilePath, modelData.startMs, modelData.endMs, modelData.name);
                                    root.requestPlayerFocus();
                                }
                            }
                            DTooltipHost {
                                target: bmSeg
                                hoverArea: bmSegM
                                text: (modelData.name || "Section") + " (" + VideoService.formatTime(modelData.startMs) + " → " + VideoService.formatTime(modelData.endMs) + ")"
                                side: "top"
                            }
                        }
                    }
                }
            }

            Rectangle {
                implicitWidth: durTimeText.implicitWidth + 20
                implicitHeight: 26
                radius: 13
                color: Theme.surfaceContainerHighest
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
                Layout.alignment: Qt.AlignVCenter

                StyledText {
                    id: durTimeText
                    anchors.centerIn: parent
                    text: VideoService.formatTime(VideoService.duration)
                    font.family: Theme.monoFontFamily
                    font.pixelSize: Style.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceVariantText
                }
            }

            // Segmented PiP & Fullscreen buttons
            RowLayout {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                Rectangle {
                    id: pipSegBtn
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (pipSegM.containsMouse || pipSegM.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (pipSegM.containsMouse || pipSegM.pressed) ? parent.outerR : parent.innerR
                    color: pipSegM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: pipSegM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: pipSegM.pressed ? 0.94 : (pipSegM.containsMouse ? 1.04 : 1.0)
                    Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: VideoService.pipMode ? "close_fullscreen" : "picture_in_picture_alt"; size: Style.iconSizeSmall; color: pipSegM.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: pipSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.togglePip() }
                    DTooltipHost { target: pipSegBtn; hoverArea: pipSegM; text: VideoService.pipMode ? "Exit PiP (Ctrl+P)" : "Picture in Picture (Ctrl+P)"; side: "top" }
                }

                Rectangle {
                    id: fitSegBtn
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    radius: fitSegM.containsMouse ? height / 2 : 6
                    color: fitSegM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: fitSegM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: fitSegM.pressed ? 0.94 : (fitSegM.containsMouse ? 1.04 : 1.0)
                    Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: "aspect_ratio"; size: Style.iconSizeSmall; color: fitSegM.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: fitSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { VideoService.cycleVideoFitMode(); root.requestPlayerFocus(); } }
                    DTooltipHost { target: fitSegBtn; hoverArea: fitSegM; text: "Display: " + VideoService.getVideoFitModeLabel() + " (click to cycle)"; side: "top" }
                }

                Rectangle {
                    id: fsSegBtn
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (fsSegM.containsMouse || fsSegM.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (fsSegM.containsMouse || fsSegM.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: fsSegM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: fsSegM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: fsSegM.pressed ? 0.94 : (fsSegM.containsMouse ? 1.04 : 1.0)
                    Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: VideoService.isFullscreen ? "fullscreen_exit" : "fullscreen"; size: Style.iconSizeSmall; color: fsSegM.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: fsSegM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.isFullscreen = !VideoService.isFullscreen }
                    DTooltipHost { target: fsSegBtn; hoverArea: fsSegM; text: VideoService.isFullscreen ? "Exit Fullscreen (F)" : "Fullscreen (F)"; side: "top" }
                }
            }
        }

        // Control Buttons
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Style.buttonHeightS

            // Left cluster: Volume - Icon by default, expands to pill with slider + percentage on hover
            Item {
                id: volumeCluster
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: volumeHover.hovered || volSlider.visualFocus ? 190 : Style.buttonHeightS
                height: Style.buttonHeightS
                clip: true

                HoverHandler {
                    id: volumeHover
                }

                Behavior on width {
                    DAnim {
                        duration: 280
                        easing.bezierCurve: Style.expressiveCurves.standard
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: (volumeHover.hovered || volSlider.visualFocus) ? height / 2 : (Theme.cornerRadiusS ?? 8)
                    color: (volumeHover.hovered || volSlider.visualFocus) ? Theme.withAlpha(Theme.primary, 0.28) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.color: volumeHover.hovered ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    border.width: 1

                    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on color {
                        DColorAnim { duration: Theme.shortDuration }
                    }
                    Behavior on border.color {
                        DColorAnim { duration: Theme.shortDuration }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: (volumeHover.hovered || volSlider.visualFocus) ? 4 : 2
                        anchors.rightMargin: (volumeHover.hovered || volSlider.visualFocus) ? 8 : 2
                        spacing: (volumeHover.hovered || volSlider.visualFocus) ? 6 : 0

                        DActionButton {
                            id: volIconBtn
                            iconName: VideoService.isMuted || VideoService.volume === 0 ? "volume_off" : (VideoService.volume < 0.5 ? "volume_down" : "volume_up")
                            iconSize: Style.iconSize
                            buttonSize: Style.buttonHeightS - 4
                            iconColor: Theme.surfaceText
                            tooltipText: VideoService.isMuted ? "Unmute" : "Mute"
                            tooltipSide: "top"
                            onClicked: VideoService.toggleMute()
                        }

                        // Slider appears on hover
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            visible: volumeCluster.width > Style.iconButtonSize + 40
                            opacity: visible ? 1.0 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: 150 }
                            }

                            DSlider {
                                id: volSlider
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 8
                                minimum: 0
                                maximum: SettingsData.allowExtendedVolume ? Math.max(200, Math.round(VideoService.volume * 100)) : 100
                                value: VideoService.isMuted ? 0 : Math.round(VideoService.volume * 100)
                                size: "s"
                                showValue: false
                                fillColor: Theme.primary
                                trackColor: Theme.surfaceContainerLow
                                onSliderValueChanged: newValue => {
                                    VideoService.setVolume(newValue / 100);
                                    root.requestPlayerFocus();
                                }
                            }
                        }

                        // Percentage indicator
                        StyledText {
                            visible: volumeCluster.width > Style.iconButtonSize + 40
                            opacity: visible ? 1.0 : 0.0
                            text: (VideoService.isMuted ? "0" : Math.round(VideoService.volume * 100)) + "%"
                            font.family: Theme.monoFontFamily
                            font.pixelSize: Style.fontSizeSmall - 1
                            font.weight: Font.Medium
                            color: Theme.surfaceVariantText
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }

                MouseArea {
                    id: volumeHoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }
            }

            // Playback cluster (strictly centered)
            RowLayout {
                anchors.centerIn: parent
                spacing: 4
                readonly property real outerR: Style.buttonHeightS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                // Step Back 10s (First)
                Rectangle {
                    id: back10Btn
                    implicitWidth: Style.buttonHeightS
                    implicitHeight: Style.buttonHeightS
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (back10M.containsMouse || back10M.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (back10M.containsMouse || back10M.pressed) ? parent.outerR : parent.innerR
                    color: back10M.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: back10M.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: back10M.pressed ? 0.94 : (back10M.containsMouse ? 1.04 : 1.0)
                    Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: "replay_10"; size: Style.iconSizeMedium; color: back10M.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: back10M; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(-10000) }
                    DTooltipHost { target: back10Btn; hoverArea: back10M; text: "Back 10s (Left)"; side: "top" }
                }

                // Prev Video (Mid)
                Rectangle {
                    id: prevVidBtn
                    visible: VideoService.fileList.length > 1
                    implicitWidth: Style.buttonHeightS
                    implicitHeight: Style.buttonHeightS
                    radius: (prevVidM.containsMouse || prevVidM.pressed) ? parent.outerR : parent.innerR
                    color: prevVidM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: prevVidM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: prevVidM.pressed ? 0.94 : (prevVidM.containsMouse ? 1.04 : 1.0)
                    Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: "skip_previous"; size: Style.iconSize; color: prevVidM.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: prevVidM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.prevVideo() }
                    DTooltipHost { target: prevVidBtn; hoverArea: prevVidM; text: "Previous Video (PageUp)"; side: "top" }
                }

                // Play / Pause main button — M3E shape-morphing button
                Rectangle {
                    width: Style.buttonHeightS
                    height: Style.buttonHeightS
                    radius: playMouse.pressed ? M3E.pressRadiusS : (VideoService.isPlaying && !playMouse.containsMouse ? M3E.pressRadiusM : height / 2)
                    scale: playMouse.pressed ? M3E.iconBtnPressScale : (playMouse.containsMouse ? 1.05 : 1.0)
                    color: playMouse.containsMouse ? Theme.primaryContainer : Theme.primary
                    Layout.alignment: Qt.AlignVCenter

                    Behavior on radius {
                        DAnim {
                            duration: M3E.spatialFastMs
                            easing.bezierCurve: M3E.curveFastSpatial
                        }
                    }

                    Behavior on scale {
                        DAnim {
                            duration: M3E.spatialFastMs
                            easing.bezierCurve: M3E.curveFastSpatial
                        }
                    }

                    Behavior on color {
                        DColorAnim {
                            duration: M3E.effectsFastMs
                            easing.bezierCurve: M3E.curveFastEffects
                        }
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: VideoService.isPlaying ? "pause" : "play_arrow"
                        size: Style.iconSize
                        filled: true
                        color: playMouse.containsMouse ? Theme.onPrimaryContainer : Theme.onPrimary
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.togglePlay()
                    }

                    DTooltipHost {
                        target: parent
                        hoverArea: playMouse
                        text: VideoService.isPlaying ? "Pause (Space)" : "Play (Space)"
                        side: "top"
                    }
                }

                // Next Video (Mid)
                Rectangle {
                    id: nextVidBtn
                    visible: VideoService.fileList.length > 1
                    implicitWidth: Style.buttonHeightS
                    implicitHeight: Style.buttonHeightS
                    radius: (nextVidM.containsMouse || nextVidM.pressed) ? parent.outerR : parent.innerR
                    color: nextVidM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: nextVidM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: nextVidM.pressed ? 0.94 : (nextVidM.containsMouse ? 1.04 : 1.0)
                    Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: "skip_next"; size: Style.iconSize; color: nextVidM.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: nextVidM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.nextVideo() }
                    DTooltipHost { target: nextVidBtn; hoverArea: nextVidM; text: "Next Video (PageDown)"; side: "top" }
                }

                // Forward 10s (Last)
                Rectangle {
                    id: fwd10Btn
                    implicitWidth: Style.buttonHeightS
                    implicitHeight: Style.buttonHeightS
                    topLeftRadius: (fwd10M.containsMouse || fwd10M.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (fwd10M.containsMouse || fwd10M.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: fwd10M.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: fwd10M.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: fwd10M.pressed ? 0.94 : (fwd10M.containsMouse ? 1.04 : 1.0)
                    Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    DIcon { anchors.centerIn: parent; name: "forward_10"; size: Style.iconSizeMedium; color: fwd10M.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea { id: fwd10M; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.seekRelative(10000) }
                    DTooltipHost { target: fwd10Btn; hoverArea: fwd10M; text: "Forward 10s (Right)"; side: "top" }
                }
            }

            // Right cluster: Audio + Subtitle + Speed DDropdowns (First / Mid / Last)
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                readonly property real outerR: Style.buttonHeightS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8

                DDropdown {
                    id: audioDropdown
                    visible: VideoService.audioTracks.length > 1
                    showLabel: true
                    dropdownWidth: 136
                    popupWidth: 180
                    openUpwards: true
                    options: VideoService.audioTracks.length > 0 ? VideoService.audioTracks.map(t => t.label) : ["Default"]
                    optionValues: VideoService.audioTracks.length > 0 ? VideoService.audioTracks.map(t => String(t.index)) : ["0"]
                    optionIcons: options.map(() => "audiotrack")
                    currentValue: VideoService.audioTracks.length > 0 ? String(VideoService.activeAudioTrack) : "0"
                    onValueChanged: val => {
                        const i = optionValues.indexOf(val);
                        if (i >= 0) VideoService.requestAudioTrack(parseInt(optionValues[i], 10));
                    }
                }

                DDropdown {
                    id: subtitleDropdown
                    showLabel: true
                    dropdownWidth: 136
                    popupWidth: 180
                    openUpwards: true
                    options: ["Off"].concat(VideoService.subtitleTracks.map(t => t.label)).concat(["Select file..."])
                    optionValues: ["-1"].concat(VideoService.subtitleTracks.map(t => String(t.index))).concat(["__select_file__"])
                    optionIcons: ["subtitles_off"].concat(VideoService.subtitleTracks.map(() => "subtitles")).concat(["folder_open"])
                    currentValue: VideoService.activeSubtitleTrack < 0 ? "-1" : String(VideoService.activeSubtitleTrack)
                    onValueChanged: val => {
                        const i = optionValues.indexOf(val);
                        if (i >= 0) {
                            if (optionValues[i] === "__select_file__") {
                                VideoService.openSubtitleDialog();
                            } else {
                                VideoService.externalSubtitlePath = "";
                                VideoService.requestSubtitleTrack(parseInt(optionValues[i], 10));
                            }
                        }
                    }
                }

                DDropdown {
                    id: speedDropdown
                    showLabel: true
                    dropdownWidth: 120
                    popupWidth: 130
                    maxPopupHeight: 720 // Large enough to fit all 11 speed items without scroll fade
                    openUpwards: true
                    options: ["0.25x", "0.5x", "0.75x", "1.0x", "1.25x", "1.5x", "1.75x", "2.0x", "2.5x", "3.0x", "4.0x"]
                    optionValues: ["0.25", "0.5", "0.75", "1.0", "1.25", "1.5", "1.75", "2.0", "2.5", "3.0", "4.0"]
                    optionIcons: ["speed", "speed", "speed", "speed", "speed", "speed", "speed", "speed", "speed", "speed", "speed"]
                    currentValue: {
                        const r = VideoService.playbackRate;
                        if (r === 0.25) return "0.25";
                        if (r === 0.5) return "0.5";
                        if (r === 0.75) return "0.75";
                        if (r === 1.25) return "1.25";
                        if (r === 1.5) return "1.5";
                        if (r === 1.75) return "1.75";
                        if (r === 2.0) return "2.0";
                        if (r === 2.5) return "2.5";
                        if (r === 3.0) return "3.0";
                        if (r === 4.0) return "4.0";
                        return "1.0";
                    }
                    onValueChanged: val => {
                        const parsed = parseFloat(val);
                        if (!isNaN(parsed) && parsed > 0) {
                            VideoService.playbackRate = parsed;
                        }
                    }
                }
            }
        }
    }
}
