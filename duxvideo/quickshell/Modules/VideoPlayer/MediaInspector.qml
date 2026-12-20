import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    width: 440
    radius: Style.cornerRadiusXL
    color: Style.withAlpha(Style.surfaceContainerHigh, 0.72)
    border.color: Qt.rgba(Style.outlineVariant.r, Style.outlineVariant.g, Style.outlineVariant.b, 0.30)
    border.width: Style.outlineWidth
    clip: true

    function aspectRatioText(w, h) {
        if (!w || !h || w <= 0 || h <= 0) return "";
        let a = w, b = h;
        while (b !== 0) { const t = b; b = a % b; a = t; }
        return Math.round(w / a) + ":" + Math.round(h / a);
    }

    function audioStream() {
        const streams = VideoService.currentMeta.streams || [];
        for (let i = 0; i < streams.length; i++) {
            if (streams[i].codecType === "audio") return streams[i];
        }
        return null;
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.AllButtons
        onWheel: event => event.accepted = true
    }

    component M3Card: Rectangle {
        Layout.fillWidth: true
        property bool isFirst: false
        property bool isLast: false
        topLeftRadius: isFirst ? Theme.cornerRadiusL : 6
        topRightRadius: isFirst ? Theme.cornerRadiusL : 6
        bottomLeftRadius: isLast ? Theme.cornerRadiusL : 6
        bottomRightRadius: isLast ? Theme.cornerRadiusL : 6
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.65)
        border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeDivider)
        border.width: 1
    }

    component ActionChip: Rectangle {
        property string iconName: ""
        property string label: ""
        property int segIndex: 0
        property int segCount: 2
        signal clicked()

        readonly property real pillR: height / 2
        readonly property real leftR: M3E.leftRadius(segIndex, segCount, pillR, chipMouse.pressed, chipMouse.containsMouse, false, M3E.pressRadiusXS)
        readonly property real rightR: M3E.rightRadius(segIndex, segCount, pillR, chipMouse.pressed, chipMouse.containsMouse, false, M3E.pressRadiusXS)

        Layout.fillWidth: true
        implicitHeight: Style.buttonHeightXS
        topLeftRadius: leftR
        bottomLeftRadius: leftR
        topRightRadius: rightR
        bottomRightRadius: rightR
        scale: chipMouse.pressed ? M3E.rowPressScale : 1.0
        color: chipMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.25)
        border.width: Style.outlineWidth

        Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        Behavior on color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }

        RowLayout {
            anchors.centerIn: parent
            spacing: Style.spacingS

            DIcon {
                name: iconName
                size: Style.iconSizeSmall
                color: Theme.primary
            }

            StyledText {
                text: label
                font.pixelSize: Style.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    component SectionHeader: RowLayout {
        property string title: ""
        property string iconName: ""

        Layout.fillWidth: true
        spacing: Style.spacingS

        DIcon {
            name: iconName
            size: Style.iconSizeSmall
            color: Theme.primary
        }

        StyledText {
            Layout.fillWidth: true
            text: title
            font.pixelSize: Style.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.primary
        }
    }

    component DetailRow: RowLayout {
        property string label: ""
        property string value: ""
        property bool isMono: false
        visible: value !== ""

        Layout.fillWidth: true
        spacing: Style.spacingM

        StyledText {
            Layout.preferredWidth: 105
            text: label
            font.pixelSize: Style.fontSizeSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
        }

        StyledText {
            Layout.fillWidth: true
            text: value
            font.family: isMono ? Theme.monoFontFamily : Theme.fontFamily
            font.pixelSize: Style.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceText
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header
        Item {
            Layout.fillWidth: true
            height: Style.buttonHeightM

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.spacingL
                anchors.rightMargin: Style.spacingM
                spacing: Style.spacingS

                DIcon {
                    name: "info"
                    size: Style.iconSizeMedium
                    color: Theme.primary
                }

                StyledText {
                    Layout.fillWidth: true
                    text: "Media Details"
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }

                Rectangle {
                    id: closeInfoPill
                    implicitWidth: closeInfoRow.implicitWidth + Style.spacingM * 2
                    implicitHeight: Style.buttonHeightXS
                    radius: height / 2
                    color: closeInfoMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.24) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: closeInfoMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    scale: closeInfoMouse.pressed ? 0.94 : (closeInfoMouse.containsMouse ? 1.04 : 1.0)

                    Behavior on color { DColorAnim { duration: Theme.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Theme.shortDuration } }
                    Behavior on scale { DAnim { duration: Style.shortDuration; easing.bezierCurve: Style.expressiveCurves.standard } }

                    RowLayout {
                        id: closeInfoRow
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            width: 22
                            height: 22
                            radius: 11
                            color: Theme.primary
                            DIcon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 13
                                color: Theme.onPrimary || Theme.primaryText
                            }
                        }
                        StyledText {
                            text: "Info"
                            font.pixelSize: Style.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.primary
                        }
                    }

                    MouseArea {
                        id: closeInfoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.inspectorOpen = false
                    }
                    DTooltipHost { target: closeInfoPill; hoverArea: closeInfoMouse; text: "Close Panel (Esc)"; side: "bottom" }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.outlineVariant
            opacity: 0.2
        }

        // Scrollable content
        DFlickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: contentCol.implicitHeight + 32
            clip: true

            ColumnLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                // File Information Section
                SectionHeader {
                    title: "File Information"
                    iconName: "description"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    M3Card {
                        isFirst: true
                        implicitHeight: fileNameRow.implicitHeight + 20
                        DetailRow { id: fileNameRow; anchors.fill: parent; anchors.margins: 10; label: "File Name"; value: VideoService.currentFileName }
                    }

                    M3Card {
                        implicitHeight: formatRow.implicitHeight + 20
                        DetailRow {
                            id: formatRow
                            anchors.fill: parent
                            anchors.margins: 10
                            label: "Format"
                            value: {
                                const name = VideoService.currentFileName || "";
                                const dot = name.lastIndexOf(".");
                                return dot > 0 ? name.substring(dot + 1).toUpperCase() : "";
                            }
                            isMono: true
                        }
                    }

                    M3Card {
                        implicitHeight: locationRow.implicitHeight + 20
                        DetailRow { id: locationRow; anchors.fill: parent; anchors.margins: 10; label: "Location"; value: VideoService.currentMeta.directory || "" }
                    }

                    M3Card {
                        isLast: true
                        implicitHeight: sizeRow.implicitHeight + 20
                        DetailRow {
                            id: sizeRow
                            anchors.fill: parent
                            anchors.margins: 10
                            label: "Size"
                            value: {
                                const sz = VideoService.currentMeta.fileSize || 0;
                                if (sz <= 0) return "";
                                if (sz < 1024 * 1024) return (sz / 1024).toFixed(1) + " KB";
                                return (sz / (1024 * 1024)).toFixed(2) + " MB";
                            }
                            isMono: true
                        }
                    }
                }

                // Video Stream Section
                SectionHeader {
                    title: "Video Stream"
                    iconName: "videocam"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    M3Card {
                        isFirst: true
                        implicitHeight: resRow.implicitHeight + 20
                        DetailRow { id: resRow; anchors.fill: parent; anchors.margins: 10; label: "Resolution"; value: (VideoService.currentMeta.width > 0) ? (VideoService.currentMeta.width + " × " + VideoService.currentMeta.height) : ""; isMono: true }
                    }

                    M3Card {
                        implicitHeight: aspectRow.implicitHeight + 20
                        DetailRow { id: aspectRow; anchors.fill: parent; anchors.margins: 10; label: "Aspect Ratio"; value: root.aspectRatioText(VideoService.currentMeta.width, VideoService.currentMeta.height); isMono: true }
                    }

                    M3Card {
                        implicitHeight: vCodecRow.implicitHeight + 20
                        DetailRow { id: vCodecRow; anchors.fill: parent; anchors.margins: 10; label: "Codec"; value: VideoService.currentMeta.videoCodec ? VideoService.currentMeta.videoCodec.toUpperCase() : "" }
                    }

                    M3Card {
                        implicitHeight: durRow.implicitHeight + 20
                        DetailRow { id: durRow; anchors.fill: parent; anchors.margins: 10; label: "Duration"; value: VideoService.formatTime(VideoService.duration); isMono: true }
                    }

                    M3Card {
                        implicitHeight: bitrateRow.implicitHeight + 20
                        DetailRow { id: bitrateRow; anchors.fill: parent; anchors.margins: 10; label: "Bitrate"; value: VideoService.currentMeta.bitrate > 0 ? (Math.round(VideoService.currentMeta.bitrate / 1000) + " kbps") : ""; isMono: true }
                    }

                    M3Card {
                        isLast: true
                        implicitHeight: speedRow.implicitHeight + 20
                        DetailRow { id: speedRow; anchors.fill: parent; anchors.margins: 10; label: "Playback Speed"; value: VideoService.playbackRate + "x"; isMono: true }
                    }
                }

                // Audio Stream Section
                SectionHeader {
                    visible: audioCard.visible || VideoService.audioTracks.length > 0
                    title: "Audio Stream"
                    iconName: "audiotrack"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    visible: audioCard.visible || VideoService.audioTracks.length > 0

                    M3Card {
                        id: audioCard
                        isFirst: true
                        isLast: !audioChannelsCard.visible && !audioLangCard.visible
                        visible: VideoService.currentMeta.audioCodec !== undefined && VideoService.currentMeta.audioCodec !== ""
                        implicitHeight: aCodecRow.implicitHeight + 20
                        DetailRow { id: aCodecRow; anchors.fill: parent; anchors.margins: 10; label: "Codec"; value: VideoService.currentMeta.audioCodec ? VideoService.currentMeta.audioCodec.toUpperCase() : "" }
                    }

                    Repeater {
                        model: VideoService.audioTracks
                        delegate: M3Card {
                            required property var modelData
                            required property int index
                            isFirst: index === 0 && !audioCard.visible
                            isLast: index === VideoService.audioTracks.length - 1
                            implicitHeight: aTrkRow.implicitHeight + 20
                            DetailRow {
                                id: aTrkRow
                                anchors.fill: parent
                                anchors.margins: 10
                                label: "Audio " + (index + 1)
                                value: (modelData.label || ("Track " + (index + 1))) + (VideoService.activeAudioTrack === modelData.index ? " (Active)" : "")
                            }
                        }
                    }
                }

                // Subtitles / Captions Section
                SectionHeader {
                    visible: VideoService.subtitleTracks.length > 0
                    title: "Subtitles & Captions"
                    iconName: "subtitles"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    visible: VideoService.subtitleTracks.length > 0

                    Repeater {
                        model: VideoService.subtitleTracks
                        delegate: M3Card {
                            required property var modelData
                            required property int index
                            isFirst: index === 0
                            isLast: index === VideoService.subtitleTracks.length - 1
                            implicitHeight: sTrkRow.implicitHeight + 20
                            DetailRow {
                                id: sTrkRow
                                anchors.fill: parent
                                anchors.margins: 10
                                label: "Caption " + (index + 1)
                                value: (modelData.label || ("Subtitle " + (index + 1))) + (VideoService.activeSubtitleTrack === modelData.index ? " (Active)" : "")
                            }
                        }
                    }

                    M3Card {
                        id: audioChannelsCard
                        isLast: !audioLangCard.visible
                        visible: {
                            const s = root.audioStream();
                            return s !== null && s.channels > 0;
                        }
                        implicitHeight: aChannelsRow.implicitHeight + 20
                        DetailRow {
                            id: aChannelsRow
                            anchors.fill: parent
                            anchors.margins: 10
                            label: "Channels"
                            value: {
                                const s = root.audioStream();
                                if (!s || !s.channels) return "";
                                if (s.channels === 1) return "1 (Mono)";
                                if (s.channels === 2) return "2 (Stereo)";
                                if (s.channels === 6) return "6 (5.1)";
                                if (s.channels === 8) return "8 (7.1)";
                                return String(s.channels);
                            }
                            isMono: true
                        }
                    }

                    M3Card {
                        id: audioLangCard
                        isLast: true
                        visible: {
                            const s = root.audioStream();
                            return s !== null && !!s.language;
                        }
                        implicitHeight: aLangRow.implicitHeight + 20
                        DetailRow {
                            id: aLangRow
                            anchors.fill: parent
                            anchors.margins: 10
                            label: "Language"
                            value: {
                                const s = root.audioStream();
                                return (s && s.language) ? s.language.toUpperCase() : "";
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: M3E.groupGap

                    ActionChip {
                        segIndex: 0
                        segCount: 2
                        iconName: "content_copy"
                        label: "Copy Path"
                        onClicked: VideoService.copyPathToClipboard()
                    }

                    ActionChip {
                        segIndex: 1
                        segCount: 2
                        iconName: "folder_open"
                        label: "Open Folder"
                        onClicked: VideoService.openContainingFolder()
                    }
                }
            }
        }
    }
}
