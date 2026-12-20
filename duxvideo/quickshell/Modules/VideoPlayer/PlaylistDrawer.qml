import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    property bool open: VideoService.playlistDrawerOpen

    width: 440
    radius: Style.cornerRadiusXL
    color: Style.withAlpha(Style.surfaceContainerHigh, 0.72)
    border.color: Qt.rgba(Style.outlineVariant.r, Style.outlineVariant.g, Style.outlineVariant.b, 0.30)
    border.width: Style.outlineWidth
    clip: true

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.AllButtons
        onWheel: event => event.accepted = true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacingL
        spacing: Theme.spacingM

        // Header with title and controls
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.spacingS

            DIcon {
                name: "playlist_play"
                size: Style.iconSizeMedium
                color: Theme.primary
            }

            StyledText {
                Layout.fillWidth: true
                text: "Playlist (" + VideoService.effectivePlaylist.length + ")"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }

            // Segmented Shuffle, Loop, Sort buttons (first / mid / last)
            Row {
                spacing: 2
                Layout.alignment: Qt.AlignVCenter
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: 6

                // First: Shuffle
                Rectangle {
                    id: shuffleBtn
                    width: Style.buttonHeightXS; height: Style.buttonHeightXS
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (VideoService.playlistShuffled || shuffleMouse.containsMouse) ? parent.outerR : parent.innerR
                    bottomRightRadius: (VideoService.playlistShuffled || shuffleMouse.containsMouse) ? parent.outerR : parent.innerR
                    color: (VideoService.playlistShuffled || shuffleMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: (VideoService.playlistShuffled || shuffleMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                    DIcon {
                        anchors.centerIn: parent
                        name: "shuffle"
                        size: Style.iconSizeSmall
                        color: (VideoService.playlistShuffled || shuffleMouse.containsMouse) ? Theme.primary : Theme.surfaceVariantText
                    }
                    MouseArea {
                        id: shuffleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.toggleShufflePlaylist()
                    }
                    DTooltipHost { target: shuffleBtn; hoverArea: shuffleMouse; text: VideoService.playlistShuffled ? "Shuffle: On" : "Shuffle: Off"; side: "bottom" }
                }

                // Mid: Loop
                Rectangle {
                    id: loopBtn
                    width: Style.buttonHeightXS; height: Style.buttonHeightXS
                    radius: (VideoService.playlistLoopMode > 0 || loopMouse.containsMouse) ? parent.outerR : parent.innerR
                    color: (VideoService.playlistLoopMode > 0 || loopMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: (VideoService.playlistLoopMode > 0 || loopMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                    DIcon {
                        anchors.centerIn: parent
                        name: VideoService.playlistLoopMode === 2 ? "repeat_one" : "repeat"
                        size: Style.iconSizeSmall
                        color: (VideoService.playlistLoopMode > 0 || loopMouse.containsMouse) ? Theme.primary : Theme.surfaceVariantText
                    }
                    MouseArea {
                        id: loopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: VideoService.cycleLoopMode()
                    }
                    DTooltipHost { target: loopBtn; hoverArea: loopMouse; text: VideoService.playlistLoopMode === 2 ? "Loop: Single" : (VideoService.playlistLoopMode === 1 ? "Loop: All" : "Loop: Off"); side: "bottom" }
                }

                // Last: Sort A-Z
                Rectangle {
                    id: sortBtn
                    width: Style.buttonHeightXS; height: Style.buttonHeightXS
                    topLeftRadius: sortMouse.containsMouse ? parent.outerR : parent.innerR
                    bottomLeftRadius: sortMouse.containsMouse ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: sortMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: sortMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                    DIcon {
                        anchors.centerIn: parent
                        name: "sort_by_alpha"
                        size: Style.iconSizeSmall
                        color: sortMouse.containsMouse ? Theme.primary : Theme.surfaceVariantText
                    }
                    MouseArea {
                        id: sortMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sortPopup.open()
                    }
                    DTooltipHost { target: sortBtn; hoverArea: sortMouse; text: "Sort Playlist"; side: "bottom" }

                    Popup {
                        id: sortPopup
                        y: sortBtn.height + 6
                        x: sortBtn.width - width
                        width: 150
                        padding: 6
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                        background: Rectangle {
                            radius: Theme.cornerRadiusL
                            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.96)
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
                        }
                        contentItem: ColumnLayout {
                            spacing: 2
                            Repeater {
                                model: [
                                    { label: "A-Z", mode: "az" },
                                    { label: "Z-A", mode: "za" },
                                    { label: "Newest", mode: "newest" },
                                    { label: "Oldest", mode: "oldest" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: Theme.cornerRadiusM
                                    color: sPopM.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : "transparent"
                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        text: modelData.label
                                        font.pixelSize: Theme.fontSizeSmall
                                        color: Theme.surfaceText
                                    }
                                    MouseArea {
                                        id: sPopM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            sortPopup.close();
                                            const curr = VideoService.currentFilePath;
                                            const list = VideoService.fileList.slice();
                                            if (modelData.mode === "az") {
                                                list.sort((a, b) => a.split("/").pop().localeCompare(b.split("/").pop()));
                                            } else if (modelData.mode === "za") {
                                                list.sort((a, b) => b.split("/").pop().localeCompare(a.split("/").pop()));
                                            } else if (modelData.mode === "newest" || modelData.mode === "oldest") {
                                                const modMap = {};
                                                const vids = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
                                                for (let i = 0; i < vids.length; i++) {
                                                    if (vids[i] && vids[i].path) modMap[vids[i].path] = vids[i].modTime || 0;
                                                }
                                                list.sort((a, b) => modelData.mode === "newest" ? ((modMap[b] || 0) - (modMap[a] || 0)) : ((modMap[a] || 0) - (modMap[b] || 0)));
                                            }
                                            VideoService.fileList = list;
                                            VideoService.currentIndex = Math.max(0, list.indexOf(curr));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Close drawer pill (matches MediaInspector)
            Rectangle {
                id: closePlaylistPill
                implicitWidth: closePlaylistRow.implicitWidth + Style.spacingM * 2
                implicitHeight: Style.buttonHeightXS
                radius: height / 2
                color: closePlaylistMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.24) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: closePlaylistMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: closePlaylistMouse.pressed ? 0.94 : (closePlaylistMouse.containsMouse ? 1.04 : 1.0)

                Behavior on color { DColorAnim { duration: Theme.shortDuration } }
                Behavior on border.color { DColorAnim { duration: Theme.shortDuration } }
                Behavior on scale { DAnim { duration: Style.shortDuration; easing.bezierCurve: Style.expressiveCurves.standard } }

                RowLayout {
                    id: closePlaylistRow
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
                        text: "Playlist"
                        font.pixelSize: Style.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.primary
                    }
                }

                MouseArea {
                    id: closePlaylistMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: VideoService.playlistDrawerOpen = false
                }
                DTooltipHost { target: closePlaylistPill; hoverArea: closePlaylistMouse; text: "Close Playlist (Esc)"; side: "bottom" }
            }
        }

        // Search / Filter inside playlist
        Rectangle {
            Layout.fillWidth: true
            height: 32
            radius: 16
            color: plSearchInput.activeFocus ? Theme.surfaceContainerHighest : Theme.surfaceContainer
            border.color: plSearchInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.25)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                DIcon {
                    name: "search"
                    size: 16
                    color: plSearchInput.activeFocus ? Theme.primary : Theme.surfaceVariantText
                }

                TextInput {
                    id: plSearchInput
                    Layout.fillWidth: true
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                    property string searchQuery: ""
                    onTextChanged: searchQuery = text.trim().toLowerCase()

                    StyledText {
                        anchors.fill: parent
                        text: "Filter in playlist..."
                        color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                        font.pixelSize: Theme.fontSizeSmall
                        verticalAlignment: Text.AlignVCenter
                        visible: !plSearchInput.text && !plSearchInput.activeFocus
                    }
                }

                DIconButton {
                    visible: !!plSearchInput.text
                    iconName: "close"
                    size: "xs"
                    variant: "standard"
                    onClicked: plSearchInput.text = ""
                }
            }
        }

        // List of videos
        ListView {
            id: playlistView
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2
            clip: true

            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 150; easing.type: Easing.InQuad }
            }
            move: Transition {
                NumberAnimation { properties: "x,y"; duration: 240; easing.type: Easing.OutCubic }
            }
            displaced: Transition {
                NumberAnimation { properties: "x,y"; duration: 240; easing.type: Easing.OutCubic }
            }

            readonly property var playlistItems: {
                let items = VideoService.effectivePlaylist;
                const q = plSearchInput.searchQuery;
                if (q) {
                    items = items.filter(it => it.fileName.toLowerCase().indexOf(q) !== -1);
                }
                return items;
            }

            model: playlistItems

            delegate: Rectangle {
                id: rowItem
                required property var modelData
                required property int index

                width: playlistView.width
                height: 64
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === playlistView.count - 1
                readonly property bool isCurrent: modelData.path === VideoService.currentFilePath
                readonly property bool isSkippedAlways: VideoService.isAlwaysSkipped(modelData.path)
                readonly property bool isSkippedOnce: VideoService.isSkippedOnce(modelData.path)
                readonly property bool isPill: isCurrent || itemHover.containsMouse
                readonly property real pillR: height / 2

                topLeftRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                topRightRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                bottomLeftRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                bottomRightRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)

                Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on color { DColorAnim { duration: Theme.shortDuration } }
                Behavior on border.color { DColorAnim { duration: Theme.shortDuration } }

                opacity: isSkippedAlways ? 0.50 : (isSkippedOnce ? 0.75 : 1.0)
                color: isCurrent ? Theme.withAlpha(Theme.primary, 0.22) : (itemHover.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.80) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55))
                border.color: isCurrent ? Theme.primary : (itemHover.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider))
                border.width: 1

                MouseArea {
                    id: itemHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton
                    onClicked: VideoService.playFromPlaylist(modelData.path)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    ClippingRectangle {
                        width: 56
                        height: 36
                        radius: 10
                        color: Theme.surfaceContainer
                        Layout.alignment: Qt.AlignVCenter

                        Image {
                            id: thumbImg
                            anchors.fill: parent
                            source: modelData.thumbnail || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }

                        DIcon {
                            anchors.centerIn: parent
                            visible: thumbImg.status !== Image.Ready
                            name: isCurrent ? (VideoService.isPlaying ? "play_arrow" : "pause") : (isSkippedAlways ? "block" : (isSkippedOnce ? "skip_next" : "movie"))
                            size: 18
                            color: isCurrent ? Theme.primary : Theme.surfaceVariantText
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.fileName
                            elide: Text.ElideMiddle
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: isCurrent ? Font.DemiBold : Font.Normal
                            color: isCurrent ? Theme.onPrimaryContainer : (isSkippedAlways ? Theme.surfaceVariantText : Theme.surfaceText)
                        }

                        StyledText {
                            text: isSkippedAlways ? "Skipped always in playlist" : (isSkippedOnce ? "Skipped next time" : (isCurrent ? "Now Playing" : ""))
                            visible: !!text
                            font.pixelSize: Theme.fontSizeSmall - 2
                            color: isCurrent ? Theme.primary : Theme.surfaceVariantText
                        }
                    }

                    // Segmented Skip Once & Skip Always buttons (first / last)
                    Row {
                        spacing: 2
                        Layout.alignment: Qt.AlignVCenter
                        readonly property real outerR: 15
                        readonly property real innerR: 5

                        Rectangle {
                            id: skipOnceBtn
                            width: 30
                            height: 30
                            topLeftRadius: parent.outerR
                            bottomLeftRadius: parent.outerR
                            topRightRadius: (isSkippedOnce || skipOnceMouse.containsMouse) ? parent.outerR : parent.innerR
                            bottomRightRadius: (isSkippedOnce || skipOnceMouse.containsMouse) ? parent.outerR : parent.innerR
                            color: isSkippedOnce ? Theme.withAlpha(Theme.primary, 0.22) : (skipOnceMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.14) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65))
                            border.width: 1
                            border.color: isSkippedOnce ? Theme.primary : (skipOnceMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.5) : (Theme.outlineMedium ?? Theme.outlineVariant))

                            Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }
                            Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                            DIcon {
                                anchors.centerIn: parent
                                name: "skip_next"
                                size: 16
                                color: isSkippedOnce ? Theme.primary : Theme.surfaceVariantText
                            }
                            MouseArea {
                                id: skipOnceMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: VideoService.toggleSkipOnce(modelData.path)
                            }
                            DTooltipHost { target: skipOnceBtn; hoverArea: skipOnceMouse; text: isSkippedOnce ? "Un-skip once" : "Skip once in playlist"; side: "bottom" }
                        }

                        Rectangle {
                            id: skipAlwaysBtn
                            width: 30
                            height: 30
                            topLeftRadius: (isSkippedAlways || skipAlwaysMouse.containsMouse) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (isSkippedAlways || skipAlwaysMouse.containsMouse) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR
                            bottomRightRadius: parent.outerR
                            color: isSkippedAlways ? Theme.withAlpha(Theme.error, 0.22) : (skipAlwaysMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.14) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65))
                            border.width: 1
                            border.color: isSkippedAlways ? Theme.error : (skipAlwaysMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.5) : (Theme.outlineMedium ?? Theme.outlineVariant))

                            Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }
                            Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                            DIcon {
                                anchors.centerIn: parent
                                name: isSkippedAlways ? "visibility_off" : "visibility"
                                size: 16
                                color: isSkippedAlways ? Theme.error : Theme.surfaceVariantText
                            }
                            MouseArea {
                                id: skipAlwaysMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: VideoService.toggleSkipAlways(modelData.path)
                            }
                            DTooltipHost { target: skipAlwaysBtn; hoverArea: skipAlwaysMouse; text: isSkippedAlways ? "Include always" : "Skip always in playlist"; side: "bottom" }
                        }
                    }
                }
            }
        }
    }
}
