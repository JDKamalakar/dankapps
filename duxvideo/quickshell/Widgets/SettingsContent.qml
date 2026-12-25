import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Widgets

Item {
    id: root

    property int currentIndex: 0
    property string searchQuery: ""

    Loader {
        id: pageLoader
        anchors.fill: parent
        sourceComponent: {
            switch (root.currentIndex) {
            case 0:
                return appearancePage;
            case 1:
                return playbackPage;
            case 2:
                return libraryPage;
            case 3:
                return aboutPage;
            case 4:
                return shortcutsPage;
            case 5:
                return codecsPage;
            default:
                return appearancePage;
            }
        }

        opacity: 1.0
        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.mediumDuration ?? 200
                easing.bezierCurve: Theme.expressiveCurves.expressiveSpatial ?? Theme.expressiveCurves.standard
            }
        }
        Behavior on y {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.mediumDuration ?? 200
                easing.bezierCurve: Theme.expressiveCurves.expressiveSpatial ?? Theme.expressiveCurves.standard
            }
        }
    }

    property int _prevIndex: 0

    onCurrentIndexChanged: {
        const goingDown = currentIndex > _prevIndex;
        _prevIndex = currentIndex;
        pageLoader.opacity = 0.0;
        pageLoader.y = goingDown ? 16 : -16;
        pageSwitchTimer.restart();
    }

    Timer {
        id: pageSwitchTimer
        interval: 20
        repeat: false
        onTriggered: {
            pageLoader.opacity = 1.0;
            pageLoader.y = 0;
        }
    }

    Component {
        id: appearancePage

        SettingsPage {
            SettingsAppearanceCard {}
        }
    }

    Component {
        id: playbackPage

        SettingsPage {
            SettingsCard {
                title: "Audio"
                iconName: "volume_up"

                SettingsToggleRow {
                    iconName: "volume_up"
                    text: "Extended volume"
                    description: "Allow syncing volume above 100% with system sound"
                    checked: SettingsData.allowExtendedVolume
                    onToggled: val => SettingsData.allowExtendedVolume = val
                }
            }

            SettingsCard {
                title: "Session Restoration"
                iconName: "history"

                SettingsRow {
                    iconName: "restore"
                    title: "On app relaunch"
                    subtitle: "How to restore your last played video, queue, or playlist"
                    trailing: DDropdown {
                        id: sessionRestoreDD
                        implicitWidth: 200
                        readonly property var modeKeys: ["paused_mini", "previous", "playing_fullscreen", "ask", "never"]
                        readonly property var modeLabels: ["Restore in Miniplayer", "Previous State", "Playing in Fullscreen", "Always Ask", "Never Restore"]
                        options: modeLabels
                        currentValue: {
                            const idx = modeKeys.indexOf(SettingsData.sessionRestoreMode);
                            return idx >= 0 ? modeLabels[idx] : modeLabels[0];
                        }
                        onValueChanged: val => {
                            const idx = modeLabels.indexOf(val);
                            if (idx >= 0) SettingsData.sessionRestoreMode = modeKeys[idx];
                        }
                    }
                }

                SettingsToggleRow {
                    iconName: "view_quilt"
                    text: "OTT Style Playlist UI"
                    description: "Display playlist details in a split streaming-style layout with poster and episode grid"
                    checked: SettingsData.ottPlaylistUi
                    onToggled: val => SettingsData.ottPlaylistUi = val
                }

                SettingsToggleRow {
                    iconName: "edit"
                    text: "Open Metadata Popup on First Open"
                    description: "Prompt to search or enter series metadata when opening a playlist for the first time"
                    enabled: SettingsData.ottPlaylistUi
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45
                    checked: SettingsData.ottAutoMetadataPopup
                    onToggled: val => SettingsData.ottAutoMetadataPopup = val
                }

                SettingsRow {
                    iconName: "animation"
                    title: "Anime Metadata Priority"
                    subtitle: "Primary source for anime series metadata"
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45

                    DDropdown {
                        enabled: SettingsData.ottPlaylistUi
                        options: ["Jikan → LiveChart.me", "LiveChart.me → Jikan"]
                        currentValue: SettingsData.ottAnimeProviderPriority === "livechart" ? "LiveChart.me → Jikan" : "Jikan → LiveChart.me"
                        onValueChanged: val => {
                            SettingsData.ottAnimeProviderPriority = (val === "LiveChart.me → Jikan") ? "livechart" : "jikan";
                        }
                    }
                }

                SettingsRow {
                    iconName: "movie"
                    title: "Non-Anime Metadata Priority"
                    subtitle: "Primary source for movies and TV series metadata"
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45

                    DDropdown {
                        enabled: SettingsData.ottPlaylistUi
                        options: ["TMDB → TheTVDB", "TheTVDB → TMDB"]
                        currentValue: SettingsData.ottNonAnimeProviderPriority === "thetvdb" ? "TheTVDB → TMDB" : "TMDB → TheTVDB"
                        onValueChanged: val => {
                            SettingsData.ottNonAnimeProviderPriority = (val === "TheTVDB → TMDB") ? "thetvdb" : "tmdb";
                        }
                    }
                }
            }

            SettingsCard {
                title: "Subtitles"
                iconName: "subtitles"

                SettingsToggleRow {
                    iconName: "crop_16_9"
                    text: "Show subtitle container"
                    description: "Display a background box behind subtitle text"
                    checked: SettingsData.subtitleShowContainer
                    onToggled: val => SettingsData.subtitleShowContainer = val
                }

                SettingsButtonGroupRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "palette"
                    text: "Container color"
                    model: ["Black", "Dark", "Primary"]
                    currentIndex: SettingsData.subtitleContainerColor === "#1c1b1f" ? 1 : (SettingsData.subtitleContainerColor === Theme.primary.toString() ? 2 : 0)
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        SettingsData.subtitleContainerColor = idx === 1 ? "#1c1b1f" : (idx === 2 ? Theme.primary.toString() : "#000000");
                    }
                }

                SettingsSliderRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "opacity"
                    text: "Container opacity"
                    trailingBadge: SettingsData.subtitleContainerOpacity + "%"
                    showValuePill: false
                    minimum: 0
                    maximum: 100
                    step: 5
                    value: SettingsData.subtitleContainerOpacity
                    onSliderValueChanged: v => SettingsData.subtitleContainerOpacity = v
                }

                SettingsSliderRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "rounded_corner"
                    text: "Container corner radius"
                    trailingBadge: SettingsData.subtitleCornerRadius + " px"
                    showValuePill: false
                    minimum: 0
                    maximum: 24
                    step: 2
                    value: SettingsData.subtitleCornerRadius
                    onSliderValueChanged: v => SettingsData.subtitleCornerRadius = v
                }

                SettingsSliderRow {
                    iconName: "format_size"
                    text: "Font size"
                    trailingBadge: SettingsData.subtitleFontSize + " px"
                    showValuePill: false
                    minimum: 12
                    maximum: 36
                    step: 2
                    value: SettingsData.subtitleFontSize
                    onSliderValueChanged: v => SettingsData.subtitleFontSize = v
                }

                SettingsButtonGroupRow {
                    iconName: "format_color_text"
                    text: "Text color"
                    model: ["White", "Yellow", "Primary"]
                    currentIndex: SettingsData.subtitleTextColor === "#ffeb3b" ? 1 : (SettingsData.subtitleTextColor === Theme.primary.toString() ? 2 : 0)
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        SettingsData.subtitleTextColor = idx === 1 ? "#ffeb3b" : (idx === 2 ? Theme.primary.toString() : "#ffffff");
                    }
                }
            }

            SettingsCard {
                title: "Controls & display"
                iconName: "play_circle"

                SettingsToggleRow {
                    iconName: "visibility_off"
                    text: "Auto-hide controls"
                    description: "Automatically hide header and playback bar when idle"
                    checked: SettingsData.autoHideControls
                    onToggled: chk => SettingsData.autoHideControls = chk
                }

                SettingsButtonGroupRow {
                    iconName: "folder_open"
                    text: "External video open"
                    description: "Behavior when opening a video from file manager in a folder with multiple videos"
                    model: ["Ask", "Play all", "Selected only"]
                    currentIndex: {
                        switch (SettingsData.externalOpenFolderBehavior) {
                        case "all": return 1;
                        case "single": return 2;
                        default: return 0;
                        }
                    }
                    onSelectionChanged: (idx, sel) => {
                        if (sel) {
                            const modes = ["ask", "all", "single"];
                            SettingsData.externalOpenFolderBehavior = modes[idx];
                        }
                    }
                }

                SettingsButtonGroupRow {
                    iconName: "video_library"
                    text: "Library play mode"
                    description: "Playback behavior when clicking a video from the library All tab"
                    model: ["Single video", "Play all"]
                    currentIndex: SettingsData.libraryOpenBehavior === "all" ? 1 : 0
                    onSelectionChanged: (idx, sel) => {
                        if (sel) {
                            SettingsData.libraryOpenBehavior = idx === 1 ? "all" : "single";
                        }
                    }
                }

                SettingsButtonGroupRow {
                    iconName: "tab"
                    text: "Default player tab"
                    description: "Default section opened when launching the video library"
                    model: ["All", "Playlists", "Albums"]
                    currentIndex: {
                        switch (SettingsData.libraryDefaultTab) {
                        case "playlists": return 1;
                        case "folders": return 2;
                        default: return 0;
                        }
                    }
                    onSelectionChanged: (idx, sel) => {
                        if (sel) {
                            const tabs = ["all", "playlists", "folders"];
                            SettingsData.libraryDefaultTab = tabs[idx];
                        }
                    }
                }

                SettingsToggleRow {
                    iconName: "rounded_corner"
                    text: "Rounded video corners"
                    description: "Apply resolution-normalized rounded corners during video playback"
                    checked: SettingsData.videoPlayerRoundedCorners
                    onToggled: chk => SettingsData.videoPlayerRoundedCorners = chk
                }

                SettingsToggleRow {
                    iconName: "bolt"
                    text: "Show quick access in sidebar"
                    description: "Display quick access albums in the video library sidebar"
                    checked: SettingsData.showFavoriteAlbumsInSidebar
                    onToggled: chk => SettingsData.showFavoriteAlbumsInSidebar = chk
                }
            }
        }
    }

    Component {
        id: libraryPage

        SettingsPage {
            SettingsCard {
                title: "Audio"
                iconName: "volume_up"

                SettingsToggleRow {
                    iconName: "volume_up"
                    text: "Extended volume"
                    description: "Allow syncing volume above 100% with system sound"
                    checked: SettingsData.allowExtendedVolume
                    onToggled: val => SettingsData.allowExtendedVolume = val
                }
            }

            SettingsCard {
                title: "Session Restoration"
                iconName: "history"

                SettingsRow {
                    iconName: "restore"
                    title: "On app relaunch"
                    subtitle: "How to restore your last played video, queue, or playlist"
                    trailing: DDropdown {
                        id: sessionRestoreDD
                        implicitWidth: 200
                        readonly property var modeKeys: ["paused_mini", "previous", "playing_fullscreen", "ask", "never"]
                        readonly property var modeLabels: ["Restore in Miniplayer", "Previous State", "Playing in Fullscreen", "Always Ask", "Never Restore"]
                        options: modeLabels
                        currentValue: {
                            const idx = modeKeys.indexOf(SettingsData.sessionRestoreMode);
                            return idx >= 0 ? modeLabels[idx] : modeLabels[0];
                        }
                        onValueChanged: val => {
                            const idx = modeLabels.indexOf(val);
                            if (idx >= 0) SettingsData.sessionRestoreMode = modeKeys[idx];
                        }
                    }
                }

                SettingsToggleRow {
                    iconName: "view_quilt"
                    text: "OTT Style Playlist UI"
                    description: "Display playlist details in a split streaming-style layout with poster and episode grid"
                    checked: SettingsData.ottPlaylistUi
                    onToggled: val => SettingsData.ottPlaylistUi = val
                }

                SettingsToggleRow {
                    iconName: "edit"
                    text: "Open Metadata Popup on First Open"
                    description: "Prompt to search or enter series metadata when opening a playlist for the first time"
                    enabled: SettingsData.ottPlaylistUi
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45
                    checked: SettingsData.ottAutoMetadataPopup
                    onToggled: val => SettingsData.ottAutoMetadataPopup = val
                }

                SettingsRow {
                    iconName: "animation"
                    title: "Anime Metadata Priority"
                    subtitle: "Primary source for anime series metadata"
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45

                    DDropdown {
                        enabled: SettingsData.ottPlaylistUi
                        options: ["Jikan → LiveChart.me", "LiveChart.me → Jikan"]
                        currentValue: SettingsData.ottAnimeProviderPriority === "livechart" ? "LiveChart.me → Jikan" : "Jikan → LiveChart.me"
                        onValueChanged: val => {
                            SettingsData.ottAnimeProviderPriority = (val === "LiveChart.me → Jikan") ? "livechart" : "jikan";
                        }
                    }
                }

                SettingsRow {
                    iconName: "movie"
                    title: "Non-Anime Metadata Priority"
                    subtitle: "Primary source for movies and TV series metadata"
                    opacity: SettingsData.ottPlaylistUi ? 1.0 : 0.45

                    DDropdown {
                        enabled: SettingsData.ottPlaylistUi
                        options: ["TMDB → TheTVDB", "TheTVDB → TMDB"]
                        currentValue: SettingsData.ottNonAnimeProviderPriority === "thetvdb" ? "TheTVDB → TMDB" : "TMDB → TheTVDB"
                        onValueChanged: val => {
                            SettingsData.ottNonAnimeProviderPriority = (val === "TheTVDB → TMDB") ? "thetvdb" : "tmdb";
                        }
                    }
                }
            }

            SettingsCard {
                title: "Subtitles"
                iconName: "subtitles"

                SettingsToggleRow {
                    iconName: "crop_16_9"
                    text: "Show subtitle container"
                    description: "Display a background box behind subtitle text"
                    checked: SettingsData.subtitleShowContainer
                    onToggled: val => SettingsData.subtitleShowContainer = val
                }

                SettingsButtonGroupRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "palette"
                    text: "Container color"
                    model: ["Black", "Dark", "Primary"]
                    currentIndex: SettingsData.subtitleContainerColor === "#1c1b1f" ? 1 : (SettingsData.subtitleContainerColor === Theme.primary.toString() ? 2 : 0)
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        SettingsData.subtitleContainerColor = idx === 1 ? "#1c1b1f" : (idx === 2 ? Theme.primary.toString() : "#000000");
                    }
                }

                SettingsSliderRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "opacity"
                    text: "Container opacity"
                    trailingBadge: SettingsData.subtitleContainerOpacity + "%"
                    showValuePill: false
                    minimum: 0
                    maximum: 100
                    step: 5
                    value: SettingsData.subtitleContainerOpacity
                    onSliderValueChanged: v => SettingsData.subtitleContainerOpacity = v
                }

                SettingsSliderRow {
                    visible: SettingsData.subtitleShowContainer
                    iconName: "rounded_corner"
                    text: "Container corner radius"
                    trailingBadge: SettingsData.subtitleCornerRadius + " px"
                    showValuePill: false
                    minimum: 0
                    maximum: 24
                    step: 2
                    value: SettingsData.subtitleCornerRadius
                    onSliderValueChanged: v => SettingsData.subtitleCornerRadius = v
                }

                SettingsSliderRow {
                    iconName: "format_size"
                    text: "Font size"
                    trailingBadge: SettingsData.subtitleFontSize + " px"
                    showValuePill: false
                    minimum: 12
                    maximum: 36
                    step: 2
                    value: SettingsData.subtitleFontSize
                    onSliderValueChanged: v => SettingsData.subtitleFontSize = v
                }

                SettingsButtonGroupRow {
                    iconName: "format_color_text"
                    text: "Text color"
                    model: ["White", "Yellow", "Primary"]
                    currentIndex: SettingsData.subtitleTextColor === "#ffeb3b" ? 1 : (SettingsData.subtitleTextColor === Theme.primary.toString() ? 2 : 0)
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        SettingsData.subtitleTextColor = idx === 1 ? "#ffeb3b" : (idx === 2 ? Theme.primary.toString() : "#ffffff");
                    }
                }
            }

            SettingsCard {
                title: "Manage folders"
                iconName: "folder_managed"

                SettingsRow {
                    title: "Add folder to library"
                    subtitle: "Choose a directory to scan and display in video library"
                    iconName: "create_new_folder"
                    clickable: true
                    showChevron: true
                    onClicked: {
                        VideoService.openAddFolderDialog()
                    }
                }

                Repeater {
                    model: VideoService.watchedFolders || []

                    SettingsRow {
                        required property string modelData
                        required property int index

                        title: modelData.split('/').pop() || modelData
                        subtitle: modelData
                        iconName: "folder"

                        DActionButton {
                            iconName: "delete"
                            tooltipText: "Remove from library"
                            Accessible.name: "Remove folder"
                            onClicked: VideoService.removeWatchedFolder(modelData)
                        }
                    }
                }
            }

            SettingsCard {
                title: "Maintenance"
                iconName: "build"

                SettingsRow {
                    title: "Rescan watched library"
                    subtitle: "Scan all directories now to discover newly added or modified videos"
                    iconName: "refresh"
                    clickable: true
                    onClicked: VideoService.rescan()

                    DButton {
                        text: "Rescan"
                        onClicked: VideoService.rescan()
                    }
                }
            }
        }
    }

    Component {
        id: shortcutsPage

        SettingsPage {
            Repeater {
                model: [
                    {
                        title: "Playback",
                        icon: "play_circle",
                        items: [
                            { key: "Space", desc: "Play / Pause", icon: "play_arrow" },
                            { key: "Left / Right", desc: "Seek Back / Forward 10s", icon: "fast_forward" },
                            { key: "Shift + Left / Right", desc: "Seek Back / Forward 30s", icon: "forward_30" },
                            { key: "< / >", desc: "Decrease / Increase Speed", icon: "speed" },
                            { key: "Z", desc: "Toggle Loop", icon: "repeat" },
                            { key: "PageUp / PageDown", desc: "Previous / Next Video", icon: "skip_next" }
                        ]
                    },
                    {
                        title: "Audio & Subtitles",
                        icon: "subtitles",
                        items: [
                            { key: "Up / Down", desc: "Volume Up / Down 5%", icon: "volume_up" },
                            { key: "M", desc: "Mute / Unmute", icon: "volume_off" },
                            { key: "C", desc: "Cycle Subtitles", icon: "closed_caption" },
                            { key: "X", desc: "Cycle Audio Track", icon: "audiotrack" }
                        ]
                    },
                    {
                        title: "Zoom & Pan",
                        icon: "zoom_in",
                        items: [
                            { key: "Ctrl + Scroll", desc: "Zoom In / Out at Cursor", icon: "mouse" },
                            { key: "Ctrl + Shift + +", desc: "Zoom In (Center)", icon: "zoom_in" },
                            { key: "Ctrl + Shift + -", desc: "Zoom Out (Center)", icon: "zoom_out" },
                            { key: "Ctrl + Shift + 0", desc: "Reset Zoom", icon: "restart_alt" },
                            { key: "Ctrl + Shift + Arrows", desc: "Pan Zoomed Video", icon: "open_with" }
                        ]
                    },
                    {
                        title: "Window & View",
                        icon: "open_in_full",
                        items: [
                            { key: "F / F11", desc: "Toggle Fullscreen", icon: "fullscreen" },
                            { key: "V", desc: "Cycle Display / Fit Mode", icon: "aspect_ratio" },
                            { key: "Ctrl + P", desc: "Picture-in-Picture", icon: "picture_in_picture_alt" },
                            { key: "P", desc: "Toggle Playlist / Queue", icon: "playlist_play" },
                            { key: "I", desc: "Media Info", icon: "info" },
                            { key: "K / L / Tab", desc: "Lock / Unlock Controls", icon: "lock" },
                            { key: "Backspace", desc: "Minimize to Mini Player", icon: "branding_watermark" },
                            { key: "Esc", desc: "Unlock Controls / Close Overlay", icon: "close" }
                        ]
                    },
                    {
                        title: "File Actions",
                        icon: "folder_open",
                        items: [
                            { key: "O", desc: "Open File", icon: "file_open" },
                            { key: "D / Delete", desc: "Move to Trash", icon: "delete" },
                            { key: "U", desc: "Undo Trash", icon: "undo" }
                        ]
                    }
                ]

                delegate: SettingsCard {
                    required property var modelData
                    title: modelData.title
                    iconName: modelData.icon

                    Repeater {
                        model: modelData.items

                        delegate: SettingsRow {
                            required property var modelData
                            iconName: modelData.icon
                            title: modelData.desc
                            trailing: Rectangle {
                                implicitWidth: keyText.implicitWidth + 16
                                implicitHeight: 26
                                radius: 8
                                color: Theme.surfaceContainerHigh
                                border.width: 1
                                border.color: Theme.outlineVariant
                                StyledText {
                                    id: keyText
                                    anchors.centerIn: parent
                                    text: modelData.key
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: Theme.primary
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: codecsPage

        SettingsPage {
            SettingsCard {
                title: "Supported & Installed"
                iconName: "check_circle"

                Repeater {
                    model: [
                        { name: "H.264 (AVC)", detail: "MP4, MKV, MOV" },
                        { name: "H.265 (HEVC)", detail: "MP4, MKV" },
                        { name: "VP9 / AV1", detail: "WebM, MKV, MP4" },
                        { name: "AAC / Opus / MP3 / FLAC / Vorbis", detail: "Audio streams" }
                    ]
                    delegate: SettingsRow {
                        required property var modelData
                        iconName: "movie"
                        title: modelData.name
                        subtitle: modelData.detail
                        trailing: Rectangle {
                            implicitWidth: instTxt.implicitWidth + 14
                            implicitHeight: 24
                            radius: 12
                            color: Theme.withAlpha(Theme.primary, 0.18)
                            StyledText { id: instTxt; anchors.centerIn: parent; text: "Installed"; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.primary }
                        }
                    }
                }
            }

            SettingsCard {
                title: "Not Installed (Optional Plugins)"
                iconName: "download"

                Repeater {
                    model: [
                        { name: "Dolby AC-3 / E-AC-3", detail: "Requires gstreamer-libav / ffmpeg" },
                        { name: "DTS Audio", detail: "Requires gstreamer-plugins-bad" },
                        { name: "MPEG-2", detail: "Requires gstreamer-plugins-ugly" }
                    ]
                    delegate: SettingsRow {
                        required property var modelData
                        iconName: "extension"
                        title: modelData.name
                        subtitle: modelData.detail
                        trailing: Rectangle {
                            implicitWidth: notInstTxt.implicitWidth + 14
                            implicitHeight: 24
                            radius: 12
                            color: Theme.surfaceContainerHigh
                            StyledText { id: notInstTxt; anchors.centerIn: parent; text: "Not Installed"; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.surfaceVariantText }
                        }
                    }
                }
            }

            SettingsCard {
                title: "Unsupported (QtMultimedia)"
                iconName: "block"

                Repeater {
                    model: [
                        { name: "Dolby Vision (Profile 5/7/8)", detail: "Requires libmpv / hardware DV pipeline" },
                        { name: "Blu-ray PGS / VobSub", detail: "Bitmap subtitles not supported by QtMultimedia" }
                    ]
                    delegate: SettingsRow {
                        required property var modelData
                        iconName: "error_outline"
                        title: modelData.name
                        subtitle: modelData.detail
                        trailing: Rectangle {
                            implicitWidth: unsupTxt.implicitWidth + 14
                            implicitHeight: 24
                            radius: 12
                            color: Theme.withAlpha(Theme.error, 0.16)
                            StyledText { id: unsupTxt; anchors.centerIn: parent; text: "Unsupported"; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.error }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: aboutPage

        SettingsPage {
            spacing: Theme.spacingL

            DHeroCard {
                brand: "DUX Video Player"
                caption: "v0.7.0 • Part of the Dux Shell ecosystem."

                DButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Support Dux Labs"
                    iconName: "favorite"
                    backgroundColor: Theme.primary
                    textColor: Theme.onPrimary
                    onClicked: Qt.openUrlExternally("https://ko-fi.com/duxlabs")
                }
            }

            DCard {
                width: parent.width
                height: aboutText.implicitHeight + pad * 2
                pad: Theme.spacingL
                restRadius: Theme.groupedListOuterRadius
                color: SettingsMetrics.rowColor

                StyledText {
                    id: aboutText
                    width: parent.width
                    text: 'DUX Video Player is a hardware-accelerated video player utility for the modern Linux desktop with a <a href="https://m3.material.io/" style="text-decoration:none; color:%1;">material 3 inspired</a> design, part of the Dux Shell ecosystem.<br /><br />Built with <a href="https://quickshell.org" style="text-decoration:none; color:%1;">Quickshell</a> and <a href="https://go.dev" style="text-decoration:none; color:%1;">Go</a>.'.arg(Theme.primary)
                    textFormat: Text.RichText
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    linkColor: Theme.primary
                    wrapMode: Text.WordWrap
                    onLinkActivated: url => Qt.openUrlExternally(url)
                }
            }

            SettingsGroup {
                width: parent.width

                Repeater {
                    model: [
                        { icon: "menu_book", accent: "blue", title: "Docs", subtitle: "duxlabs.dev/docs", url: "https://duxlabs.dev/docs" },
                        { icon: "code", accent: "purple", title: "GitHub", subtitle: "github.com/JDKamalakar/dankapps", url: "https://github.com/JDKamalakar/dankapps" },
                        { icon: "gavel", accent: "green", title: "License", subtitle: "MIT License", url: "https://github.com/JDKamalakar/dankapps/blob/master/LICENSE" }
                    ]

                    SettingsRow {
                        id: aboutLinkRow
                        required property var modelData
                        required property int index

                        width: parent.width
                        iconName: modelData.icon
                        accent: modelData.accent
                        title: modelData.title
                        subtitle: modelData.subtitle
                        clickable: true
                        isFirstInGroup: index === 0
                        isLastInGroup: index === 2
                        onClicked: Qt.openUrlExternally(aboutLinkRow.modelData.url)

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "open_in_new"
                            size: Theme.iconSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
