import QtQuick
import QtQuick.Dialogs
import QtQuick
import QtQuick.Controls
import QtQuick
import QtQuick.Layouts
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    property var windowControls: null
    property var targetWindow: null

    property string currentSection: SettingsData.libraryDefaultTab || "all" // "all", "playlists", "folders"
    onCurrentSectionChanged: { VideoService.clearSelection(); VideoService.clearPlaylistSelection(); }
    property string selectedFolderName: ""
    onSelectedFolderNameChanged: { VideoService.clearSelection(); VideoService.clearPlaylistSelection(); }
    property var selectedPlaylistObj: null
    onSelectedPlaylistObjChanged: { VideoService.clearSelection(); VideoService.clearPlaylistSelection(); }
    readonly property var quickAccessFolders: SettingsData.quickAccessFolders || []
    readonly property var quickAccessPlaylists: SettingsData.quickAccessPlaylists || []
    function toggleQuickAccessPlaylist(plName) {
        const list = (SettingsData.quickAccessPlaylists || []).slice();
        const idx = list.indexOf(plName);
        if (idx >= 0) list.splice(idx, 1);
        else list.push(plName);
        SettingsData.quickAccessPlaylists = list;
    }
    readonly property bool includeHidden: currentViewState.includeHidden !== undefined ? currentViewState.includeHidden : (SettingsData.videoIncludeHidden || false)
    function toggleQuickAccessFolder(folderName) {
        const list = (SettingsData.quickAccessFolders || []).slice();
        const idx = list.indexOf(folderName);
        if (idx === -1) list.push(folderName);
        else list.splice(idx, 1);
        SettingsData.quickAccessFolders = list;
    }
    readonly property string sortOrder: currentViewState.sortOrder !== undefined ? currentViewState.sortOrder : SettingsData.videoSortOrder // "newest", "oldest", "az", "za"
    readonly property string dateFilter: currentViewState.dateFilter !== undefined ? currentViewState.dateFilter : SettingsData.videoDateFilter // "all", "today", "7d", "30d"
    readonly property int gridItemSize: currentViewState.gridItemSize !== undefined ? currentViewState.gridItemSize : SettingsData.videoGridItemSize
    readonly property bool groupByDate: currentViewState.groupByDate !== undefined ? currentViewState.groupByDate : SettingsData.videoGroupByDate
    property bool filterPopupOpen: false

    readonly property string currentViewKey: {
        if (root.currentSection === "folders") return "folder:" + root.selectedFolderName;
        if (root.currentSection === "playlists") return "playlist:" + (root.selectedPlaylistObj ? root.selectedPlaylistObj.name : "");
        return "all";
    }

    readonly property var currentViewState: (SettingsData.videoViewStates && SettingsData.videoViewStates[currentViewKey]) ? SettingsData.videoViewStates[currentViewKey] : ({})

    function setViewState(patch) {
        const all = Object.assign({}, SettingsData.videoViewStates || {});
        const cur = Object.assign({}, all[currentViewKey] || {});
        for (const k in patch) cur[k] = patch[k];
        all[currentViewKey] = cur;
        SettingsData.videoViewStates = all;
    }

    readonly property var filteredVideos: {
        const data = VideoService.galleryData;
        if (!data || !data.allVideos) return [];
        let list = data.allVideos.slice();

        if (root.currentSection === "folders" && root.selectedFolderName !== "") {
            list = list.filter(v => v.category === root.selectedFolderName);
        } else if (root.currentSection === "playlists" && root.selectedPlaylistObj) {
            const paths = root.selectedPlaylistObj.items || [];
            list = list.filter(v => paths.indexOf(v.path) !== -1);
        }

        if (!root.includeHidden) {
            list = list.filter(v => {
                const name = v.name || "";
                return !name.startsWith(".");
            });
        }

        if (root.dateFilter !== "all") {
            const nowSec = Math.floor(Date.now() / 1000);
            const cutoff = root.dateFilter === "today" ? (nowSec - 86400) : (root.dateFilter === "7d" ? (nowSec - 7 * 86400) : (nowSec - 30 * 86400));
            list = list.filter(v => (v.modTime || 0) >= cutoff);
        }

        const query = (VideoService.searchQuery || "").trim().toLowerCase();
        if (query) {
            list = list.filter(v => (v.name || "").toLowerCase().indexOf(query) !== -1 || (v.category || "").toLowerCase().indexOf(query) !== -1);
        }

        if (root.sortOrder === "oldest") {
            list.sort((a, b) => (a.modTime || 0) - (b.modTime || 0));
        } else if (root.sortOrder === "az") {
            list.sort((a, b) => (a.name || "").localeCompare(b.name || ""));
        } else if (root.sortOrder === "za") {
            list.sort((a, b) => (b.name || "").localeCompare(a.name || ""));
        } else {
            list.sort((a, b) => (b.modTime || 0) - (a.modTime || 0));
        }

        return list;
    }

    readonly property var groupedVideos: {
        if (!root.groupByDate) return [];
        const list = root.filteredVideos;
        const mode = SettingsData.dateGroupingMode || "monthYear";
        const now = new Date();
        const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() / 1000;
        const yesterdayStart = todayStart - 86400;
        const weekStart = todayStart - 7 * 86400;
        const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        const groups = {};
        const order = [];
        function addItem(key, item) {
            if (!groups[key]) {
                groups[key] = [];
                order.push(key);
            }
            groups[key].push(item);
        }
        for (let i = 0; i < list.length; i++) {
            const v = list[i];
            const t = v.modTime || 0;
            if (t >= todayStart) addItem("Today", v);
            else if (t >= yesterdayStart) addItem("Yesterday", v);
            else if (t >= weekStart) addItem("This Week", v);
            else if (mode === "relative") addItem("Earlier", v);
            else {
                const d = new Date(t * 1000);
                const key = mode === "year" ? String(d.getFullYear()) : (months[d.getMonth()] + " " + d.getFullYear());
                addItem(key, v);
            }
        }
        const res = [];
        for (let j = 0; j < order.length; j++) {
            const k = order[j];
            if (groups[k].length > 0) res.push({ title: k, items: groups[k] });
        }
        return res;
    }

    // Top Header with Window Controls (matches ClockWindow / ImageViewerWindow)
    Rectangle {
        id: galleryHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        implicitHeight: headerContent.implicitHeight
        color: "transparent"
        z: 20

        DWindowHeader {
            id: headerContent
            anchors.fill: parent
            controls: root.windowControls
            title: "DUX Video"
            onCloseRequested: {
                if (SettingsData.closeBehavior === "quit") {
                    Qt.quit();
                } else {
                    root.targetWindow?.close();
                }
            }
        }
    }

    // Body: Left Sidebar Navigation + Main Content Card
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: galleryHeader.bottom
        anchors.bottom: parent.bottom

        // Unified Left Navigation Sidebar
        MouseArea {
            anchors.fill: parent
            z: 45
            visible: SettingsData.sidebarFloating && sidebar._floatingRevealed
            onPressed: mouse => {
                sidebar._floatingRevealed = false;
                mouse.accepted = false;
            }
        }

        Item {
            id: sidebar
            z: 50
            property bool _floatingRevealed: true
            readonly property bool _isHidden: SettingsData.sidebarFloating && !_floatingRevealed
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: SettingsData.sidebarFloating ? (_isHidden ? 16 : videoPrimaryNav.railWidth + Theme.spacingM * 2 + Theme.spacingS) : videoPrimaryNav.railWidth

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            HoverHandler {
                id: videoSidebarHover
                onHoveredChanged: {
                    if (hovered) {
                        sidebar._floatingRevealed = true;
                        videoHideTimer.stop();
                    } else if (SettingsData.sidebarFloating) {
                        videoHideTimer.restart();
                    }
                }
            }

            Timer {
                id: videoHideTimer
                interval: SettingsData.sidebarAutoHideMs || 1500
                onTriggered: {
                    if (SettingsData.sidebarFloating && !videoSidebarHover.hovered)
                        sidebar._floatingRevealed = false;
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 5
                height: 48
                radius: 2.5
                color: Theme.primary
                opacity: 0.75
                visible: SettingsData.sidebarFloating
                z: 5
            }

            Rectangle {
                visible: SettingsData.sidebarFloating
                opacity: sidebar._isHidden ? 0 : 1
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                anchors.topMargin: Theme.spacingM
                anchors.bottomMargin: Theme.spacingM
                anchors.leftMargin: Theme.spacingS
                anchors.rightMargin: Theme.spacingS
                radius: Theme.groupedListOuterRadius ?? 16
                color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.78)
                border.color: Theme.outlineMedium ?? Theme.outlineVariant
                border.width: 1
                clip: true
            }

            ColumnLayout {
                id: videoSidebarCol
                opacity: sidebar._isHidden ? 0 : 1
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                anchors.topMargin: Theme.spacingM + (SettingsData.sidebarFloating ? 12 : 0)
                anchors.bottomMargin: Theme.spacingM + (SettingsData.sidebarFloating ? 12 : 0)
                anchors.leftMargin: SettingsData.sidebarFloating ? Theme.spacingL : Theme.spacingM
                anchors.rightMargin: SettingsData.sidebarFloating ? Theme.spacingL : 0
                spacing: Theme.spacingS

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: SettingsData.sidebarCentered ? Math.max(0, (videoSidebarCol.height - videoPrimaryNav.implicitHeight - videoBottomNav.implicitHeight - Theme.spacingS * 2) / 2) : 0
                    Behavior on Layout.preferredHeight {
                        enabled: Theme.animationsEnabled
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                }

                AppSidebarRail {
                    id: videoPrimaryNav
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    Layout.alignment: Qt.AlignTop
                    model: [
                        { icon: "movie", text: "All Videos" },
                        { icon: "playlist_play", text: "Playlists" },
                        { icon: "collections_bookmark", text: "Albums" }
                    ]
                    currentIndex: {
                        if (SettingsData.showFavoriteAlbumsInSidebar) {
                            if (root.currentSection === "folders" && root.selectedFolderName && root.quickAccessFolders.indexOf(root.selectedFolderName) !== -1) return -1;
                            if (root.currentSection === "playlists" && root.selectedPlaylistObj && root.quickAccessPlaylists.indexOf(root.selectedPlaylistObj.name) !== -1) return -1;
                        }
                        return root.currentSection === "all" ? 0 : (root.currentSection === "playlists" ? 1 : 2);
                    }
                    onActivated: index => {
                        if (index === 0) {
                            root.currentSection = "all";
                            root.selectedFolderName = "";
                            root.selectedPlaylistObj = null;
                        } else if (index === 1) {
                            root.currentSection = "playlists";
                            root.selectedFolderName = "";
                            root.selectedPlaylistObj = null;
                        } else if (index === 2) {
                            root.currentSection = "folders";
                            root.selectedFolderName = "";
                            root.selectedPlaylistObj = null;
                        }
                    }
                }

                Item {
                    id: qaSidebarHeader
                    readonly property bool showQa: SettingsData.showFavoriteAlbumsInSidebar && (root.quickAccessFolders.length > 0 || root.quickAccessPlaylists.length > 0)
                    Layout.fillWidth: true
                    Layout.preferredHeight: showQa ? 24 : 0
                    opacity: showQa ? 1.0 : 0.0
                    visible: Layout.preferredHeight > 0.5
                    clip: true

                    Behavior on Layout.preferredHeight { DAnim { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on opacity { DAnim { duration: 160; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (SettingsData.sidebarStyle || "beside") !== "icons_only"
                        spacing: 4

                        DIcon {
                            name: "bolt"
                            size: 13
                            color: Theme.primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Quick access"
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: Theme.fontWeightBold
                            color: Theme.surfaceVariantText
                            horizontalAlignment: (SettingsData.sidebarStyle || "beside") === "below" ? Text.AlignHCenter : Text.AlignLeft
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width - Theme.spacingM * 2
                        height: 1
                        visible: (SettingsData.sidebarStyle || "beside") === "icons_only"
                        color: Theme.outlineVariant
                        opacity: 0.5
                    }
                }

                AppSidebarRail {
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    opacity: qaSidebarHeader.showQa ? 1.0 : 0.0
                    visible: qaSidebarHeader.showQa

                    Behavior on opacity { DAnim { duration: 160; easing.type: Easing.OutCubic } }
                    model: {
                        const items = [];
                        for (let i = 0; i < root.quickAccessFolders.length; i++) {
                            items.push({ icon: "folder", text: root.quickAccessFolders[i] });
                        }
                        for (let j = 0; j < root.quickAccessPlaylists.length; j++) {
                            items.push({ icon: "playlist_play", text: root.quickAccessPlaylists[j] });
                        }
                        return items;
                    }
                    currentIndex: {
                        if (root.currentSection === "folders" && root.selectedFolderName) {
                            return root.quickAccessFolders.indexOf(root.selectedFolderName);
                        }
                        if (root.currentSection === "playlists" && root.selectedPlaylistObj) {
                            const idx = root.quickAccessPlaylists.indexOf(root.selectedPlaylistObj.name);
                            return idx >= 0 ? (root.quickAccessFolders.length + idx) : -1;
                        }
                        return -1;
                    }
                    onActivated: index => {
                        if (index < root.quickAccessFolders.length) {
                            const name = root.quickAccessFolders[index];
                            if (!name) return;
                            root.currentSection = "folders";
                            root.selectedPlaylistObj = null;
                            root.selectedFolderName = name;
                        } else {
                            const pIdx = index - root.quickAccessFolders.length;
                            const pName = root.quickAccessPlaylists[pIdx];
                            if (!pName) return;
                            root.currentSection = "playlists";
                            root.selectedFolderName = "";
                            root.selectedPlaylistObj = { name: pName, items: VideoService.customPlaylists[pName] || [] };
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                // Settings Button Unified at Sidebar Bottom
                AppSidebarRail {
                    id: videoBottomNav
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    model: [{ icon: "settings", text: "Settings" }]
                    currentIndex: VideoService.settingsOpen ? 0 : -1
                    onActivated: {
                        VideoService.settingsOpen = true;
                    }
                }
            }
        }

        // Main Content Card
        Rectangle {
            id: mainContentCard
            anchors.left: (SettingsData.sidebarFloating && sidebar._isHidden) ? parent.left : sidebar.right
            anchors.leftMargin: Theme.spacingM
            anchors.top: parent.top
            anchors.topMargin: Theme.spacingM
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingM
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.spacingM
            radius: Theme.cornerRadiusXL
            color: Theme.foregroundColor(Theme.surfaceContainer, true)
            border.width: Style.outlineWidth
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.25)
            clip: true

            // Sub-view: Playlists Grid (matches Albums Grid)
            GridView {
                id: playlistsListView
                readonly property real gridGap: Theme.spacingM
                readonly property real availW: Math.max(100, mainContentCard.width - Theme.spacingM * 2)
                readonly property int cols: Math.max(1, Math.floor((availW + gridGap) / (root.gridItemSize + gridGap)))
                readonly property real cardW: (availW - (cols - 1) * gridGap) / cols
                readonly property real cardH: SettingsData.thumbnailAspectRatio === "rectangle" ? Math.round(cardW * 0.5625) : cardW
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.top: parent.top
                anchors.topMargin: Theme.spacingM
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingM
                width: availW + gridGap
                topMargin: 68
                cellWidth: cardW + gridGap
                cellHeight: cardH + 36 + gridGap
                clip: true
                visible: root.currentSection === "playlists" && !root.selectedPlaylistObj
                model: {
                    const q = (VideoService.searchQuery || "").trim().toLowerCase();
                    return Object.keys(VideoService.customPlaylists)
                        .filter(k => !q || k.toLowerCase().indexOf(q) !== -1)
                        .map(k => ({ name: k, items: VideoService.customPlaylists[k] || [] }));
                }

                header: Column {
                    width: playlistsListView.width - playlistsListView.gridGap
                    spacing: Style.spacingL
                    bottomPadding: Style.spacingM

                    Column {
                        width: parent.width
                        spacing: Style.spacingM
                        clip: true
                        opacity: root.quickAccessPlaylists.length > 0 ? 1.0 : 0.0
                        height: root.quickAccessPlaylists.length > 0 ? implicitHeight : 0
                        visible: height > 0.5

                        Behavior on opacity { DAnim { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on height { DAnim { duration: 200; easing.type: Easing.OutCubic } }

                        RowLayout {
                            spacing: Style.spacingS
                            DIcon { name: "bolt"; size: Theme.iconSizeMedium; color: Theme.primary }
                            StyledText { text: "Quick Access"; font.pixelSize: Theme.fontSizeLarge; font.weight: Theme.fontWeightBold; color: Theme.surfaceText }
                        }

                        Flow {
                            width: parent.width
                            spacing: playlistsListView.gridGap
                            add: Transition {
                                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
                                NumberAnimation { property: "scale"; from: 0.88; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                            }
                            move: Transition {
                                NumberAnimation { properties: "x,y"; duration: 200; easing.type: Easing.OutCubic }
                            }
                            Repeater {
                                model: root.quickAccessPlaylists.map(k => ({ name: k, items: VideoService.customPlaylists[k] || [] }))
                                delegate: Item {
                                    id: qaPlDelegate
                                    required property var modelData
                                    width: playlistsListView.cardW
                                    height: playlistsListView.cardH + 36
                                    opacity: 0.0
                                    scale: 0.90
                                    Component.onCompleted: {
                                        opacity = 1.0;
                                        scale = 1.0;
                                    }
                                    Behavior on opacity { DAnim { duration: 200; easing.type: Easing.OutCubic } }
                                    Behavior on scale { DAnim { duration: 200; easing.type: Easing.OutCubic } }

                                    readonly property var plVideos: {
                                        const paths = qaPlDelegate.modelData.items || [];
                                        const vids = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
                                        const found = [];
                                        for (let i = paths.length - 1; i >= 0; i--) {
                                            for (let j = 0; j < vids.length; j++) {
                                                if (vids[j] && vids[j].path === paths[i]) {
                                                    found.push(vids[j]);
                                                    break;
                                                }
                                            }
                                        }
                                        found.sort((a, b) => (b.modTime || 0) - (a.modTime || 0));
                                        return found.slice(0, 1);
                                    }

                                    Column {
                                        anchors.fill: parent
                                        spacing: 6

                                        ClippingRectangle {
                                            width: parent.width
                                            height: playlistsListView.cardH
                                            radius: Theme.cornerRadiusL
                                            color: qaPlCardMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                            border.color: qaPlCardMouse.containsMouse ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.25)
                                            border.width: qaPlCardMouse.containsMouse ? 1.5 : 1

                                            Image {
                                                anchors.fill: parent
                                                visible: qaPlDelegate.plVideos.length > 0 && !!qaPlDelegate.plVideos[0].thumbnail
                                                source: (qaPlDelegate.plVideos.length > 0 && qaPlDelegate.plVideos[0].thumbnail) ? ("file://" + qaPlDelegate.plVideos[0].thumbnail) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }

                                            DIcon {
                                                anchors.centerIn: parent
                                                visible: qaPlDelegate.plVideos.length === 0 || !qaPlDelegate.plVideos[0].thumbnail
                                                name: "playlist_play"
                                                size: 36
                                                color: Theme.withAlpha(Theme.primary, 0.7)
                                            }

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 6
                                                width: 28; height: 28; radius: 14
                                                color: Theme.primary
                                                border.width: 1.5; border.color: "#ffffff"
                                                DIcon { anchors.centerIn: parent; name: "keep"; size: 16; color: "#ffffff" }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleQuickAccessPlaylist(qaPlDelegate.modelData.name) }
                                            }

                                            Rectangle {
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: 6
                                                width: 28; height: 28
                                                radius: qaPlPlayMouse.containsMouse ? 14 : (Theme.cornerRadiusS ?? 8)
                                                opacity: ((qaPlDelegate.modelData.items && qaPlDelegate.modelData.items.length > 0) && (qaPlCardMouse.containsMouse || qaPlPlayMouse.containsMouse)) ? 1.0 : 0.0
                                                visible: opacity > 0.01
                                                color: qaPlPlayMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(0, 0, 0, 0.72)
                                                border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.75)
                                                Behavior on opacity { DAnim { duration: 150; easing.type: Easing.OutCubic } }
                                                Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                                DIcon { anchors.centerIn: parent; name: "play_arrow"; size: 16; color: "#ffffff" }
                                                MouseArea { id: qaPlPlayMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.playCustomPlaylist(qaPlDelegate.modelData.name) }
                                            }
                                        }

                                        RowLayout {
                                            width: parent.width
                                            spacing: 6
                                            DIcon { name: "playlist_play"; size: 15; color: Theme.primary }
                                            Item {
                                                Layout.fillWidth: true
                                                height: qaPlTitle.implicitHeight
                                                clip: true
                                                StyledText {
                                                    id: qaPlTitle
                                                    text: qaPlDelegate.modelData.name || "Untitled Playlist"
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    font.weight: Font.Medium
                                                    color: Theme.surfaceText
                                                    maximumLineCount: 1
                                                    elide: (qaPlCardMouse.containsMouse && implicitWidth > parent.width) ? Text.ElideNone : Text.ElideRight
                                                    width: (qaPlCardMouse.containsMouse && implicitWidth > parent.width) ? implicitWidth : parent.width
                                                    SequentialAnimation on x {
                                                        running: qaPlCardMouse.containsMouse && qaPlTitle.implicitWidth > qaPlTitle.parent.width
                                                        loops: Animation.Infinite
                                                        onRunningChanged: if (!running) qaPlTitle.x = 0
                                                        PauseAnimation { duration: 350 }
                                                        NumberAnimation { to: -(qaPlTitle.implicitWidth - qaPlTitle.parent.width + 8); duration: Math.max(1200, (qaPlTitle.implicitWidth - qaPlTitle.parent.width) * 25); easing.type: Easing.Linear }
                                                        PauseAnimation { duration: 600 }
                                                        NumberAnimation { to: 0; duration: 300; easing.type: Easing.OutCubic }
                                                    }
                                                }
                                            }
                                            DIcon { name: "movie"; size: 13; color: Theme.surfaceVariantText }
                                            StyledText { text: (qaPlDelegate.modelData.items ? qaPlDelegate.modelData.items.length : 0); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                                        }
                                    }

                                    MouseArea {
                                        id: qaPlCardMouse
                                        anchors.fill: parent
                                        z: -1
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton) {
                                                const pt = qaPlCardMouse.mapToItem(null, mouse.x, mouse.y);
                                                playlistContextMenu.openAt(qaPlDelegate.modelData.name, pt.x, pt.y);
                                            } else {
                                                root.selectedPlaylistObj = qaPlDelegate.modelData;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        spacing: Style.spacingS
                        DIcon { name: "playlist_play"; size: Theme.iconSizeMedium; color: Theme.primary }
                        StyledText { text: "Playlists"; font.pixelSize: Theme.fontSizeLarge; font.weight: Theme.fontWeightBold; color: Theme.surfaceText }
                    }
                }

                delegate: Item {
                    id: plDelegate
                    required property var modelData
                    required property int index
                    width: playlistsListView.cardW
                    height: playlistsListView.cardH + 36
                    readonly property bool isPlSelected: VideoService.isPlaylistSelected(plDelegate.modelData.name)
                    readonly property bool isPlMenuOpen: playlistContextMenu.visible && playlistContextMenu.targetPlaylist === plDelegate.modelData.name

                    readonly property var plVideos: {
                        const paths = plDelegate.modelData.items || [];
                        const vids = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
                        const found = [];
                        for (let i = paths.length - 1; i >= 0; i--) {
                            for (let j = 0; j < vids.length; j++) {
                                if (vids[j] && vids[j].path === paths[i]) {
                                    found.push(vids[j]);
                                    break;
                                }
                            }
                        }
                        found.sort((a, b) => (b.modTime || 0) - (a.modTime || 0));
                        return found.slice(0, 4);
                    }

                    Column {
                        anchors.fill: parent
                        spacing: 6

                        ClippingRectangle {
                            width: parent.width
                            height: playlistsListView.cardH
                            radius: Theme.cornerRadiusL
                            color: plDelegate.isPlSelected
                                ? Theme.withAlpha(Theme.primary, plMouse.containsMouse ? 0.42 : 0.34)
                                : (plDelegate.isPlMenuOpen ? Theme.withAlpha(Theme.primary, 0.42) : (plMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh))
                            border.color: (plMouse.containsMouse || plDelegate.isPlSelected || plDelegate.isPlMenuOpen) ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.25)
                            border.width: (plMouse.containsMouse || plDelegate.isPlSelected || plDelegate.isPlMenuOpen) ? 1.5 : 1

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: (plDelegate.isPlSelected || plDelegate.isPlMenuOpen) ? 10 : 0
                                radius: (plDelegate.isPlSelected || plDelegate.isPlMenuOpen) ? Style.cornerRadiusM : Theme.cornerRadiusL
                                color: "transparent"
                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                                Image {
                                    id: plCardCoverImg
                                    anchors.fill: parent
                                    readonly property string customPlThumb: (SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[plDelegate.modelData.name]) ? SettingsData.customPlaylistThumbnails[plDelegate.modelData.name] : ""
                                    readonly property string resolvedThumb: customPlThumb || ((plDelegate.plVideos.length > 0 && plDelegate.plVideos[0].thumbnail) ? plDelegate.plVideos[0].thumbnail : "")
                                    visible: opacity > 0
                                    opacity: (resolvedThumb !== "" && status === Image.Ready) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                    source: resolvedThumb ? ((resolvedThumb.startsWith("http://") || resolvedThumb.startsWith("https://") || resolvedThumb.startsWith("file://")) ? resolvedThumb : ("file://" + resolvedThumb)) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                DLoadingIndicator {
                                    anchors.centerIn: parent
                                    visible: plCardCoverImg.resolvedThumb !== "" && plCardCoverImg.status === Image.Loading
                                }

                                DIcon {
                                    anchors.centerIn: parent
                                    visible: !((SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[plDelegate.modelData.name]) || (plDelegate.plVideos.length > 0 && plDelegate.plVideos[0].thumbnail))
                                    name: "playlist_play"
                                    size: 36
                                    color: Theme.withAlpha(Theme.primary, 0.7)
                                }
                            }

                            // Top-left Selection Check Badge
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: (plDelegate.isPlSelected || plDelegate.isPlMenuOpen) ? 14 : 8
                                width: 22; height: 22; radius: 11
                                visible: VideoService.playlistSelectionMode || plMouse.containsMouse
                                color: plDelegate.isPlSelected ? Theme.primary : Qt.rgba(0, 0, 0, 0.55)
                                border.color: plDelegate.isPlSelected ? Theme.primary : Qt.rgba(1, 1, 1, 0.7)
                                border.width: 1.5
                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                DIcon { anchors.centerIn: parent; visible: plDelegate.isPlSelected; name: "check"; size: 13; color: Theme.onPrimary || "#ffffff" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.toggleSelectPlaylist(plDelegate.modelData.name) }
                            }

                            // Top-right Pin to Sidebar button (matches Album pin UI)
                            Rectangle {
                                id: plPinBtn
                                readonly property bool isPinned: root.quickAccessPlaylists.indexOf(plDelegate.modelData.name) !== -1
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 6
                                width: 28
                                height: 28
                                radius: (isPinned || plPinMouse.containsMouse || plPinMouse.pressed) ? height / 2 : (Theme.cornerRadiusS ?? 8)
                                opacity: (plMouse.containsMouse || isPinned || plPinMouse.containsMouse) ? 1.0 : 0.0
                                visible: opacity > 0.01
                                color: isPinned ? Theme.primary : (plPinMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(0, 0, 0, 0.72))
                                border.width: 1.5
                                border.color: isPinned ? "#ffffff" : Qt.rgba(1, 1, 1, 0.75)
                                scale: plPinMouse.pressed ? 0.92 : (plPinMouse.containsMouse ? 1.06 : 1.0)

                                Behavior on opacity { DAnim { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                Behavior on color { DColorAnim { duration: Style.shortDuration } }

                                DIcon {
                                    anchors.centerIn: parent
                                    name: "keep"
                                    size: 16
                                    color: "#ffffff"
                                }

                                MouseArea {
                                    id: plPinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleQuickAccessPlaylist(plDelegate.modelData.name)
                                }
                                DTooltipHost { target: plPinBtn; hoverArea: plPinMouse; text: plPinBtn.isPinned ? "Unpin from sidebar" : "Pin to sidebar"; side: "bottom" }
                            }

                            // Bottom-right Instant Play button (matches Album pin UI)
                            Rectangle {
                                id: plPlayBtn
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 6
                                width: 28
                                height: 28
                                radius: (plPlayMouse.containsMouse || plPlayMouse.pressed) ? height / 2 : (Theme.cornerRadiusS ?? 8)
                                opacity: ((plDelegate.modelData.items && plDelegate.modelData.items.length > 0) && (plMouse.containsMouse || plPlayMouse.containsMouse)) ? 1.0 : 0.0
                                visible: opacity > 0.01
                                color: plPlayMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(0, 0, 0, 0.72)
                                border.width: 1.5
                                border.color: Qt.rgba(1, 1, 1, 0.75)
                                scale: plPlayMouse.pressed ? 0.92 : (plPlayMouse.containsMouse ? 1.06 : 1.0)

                                Behavior on opacity { DAnim { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                Behavior on color { DColorAnim { duration: Style.shortDuration } }

                                DIcon {
                                    anchors.centerIn: parent
                                    name: "play_arrow"
                                    size: 16
                                    color: "#ffffff"
                                }

                                MouseArea {
                                    id: plPlayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: VideoService.playCustomPlaylist(plDelegate.modelData.name)
                                }
                                DTooltipHost { target: plPlayBtn; hoverArea: plPlayMouse; text: "Play playlist"; side: "top" }
                            }
                        }

                        RowLayout {
                            width: parent.width
                            spacing: 6
                            DIcon {
                                name: "playlist_play"
                                size: 15
                                color: Theme.primary
                            }
                            Item {
                                Layout.fillWidth: true
                                height: plTitleText.implicitHeight
                                clip: true
                                StyledText {
                                    id: plTitleText
                                    text: plDelegate.modelData.name || "Untitled Playlist"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                    maximumLineCount: 1
                                    elide: (plMouse.containsMouse && implicitWidth > parent.width) ? Text.ElideNone : Text.ElideRight
                                    width: (plMouse.containsMouse && implicitWidth > parent.width) ? implicitWidth : parent.width
                                    SequentialAnimation on x {
                                        running: plMouse.containsMouse && plTitleText.implicitWidth > plTitleText.parent.width
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) plTitleText.x = 0
                                        PauseAnimation { duration: 350 }
                                        NumberAnimation { to: -(plTitleText.implicitWidth - plTitleText.parent.width + 8); duration: Math.max(1200, (plTitleText.implicitWidth - plTitleText.parent.width) * 25); easing.type: Easing.Linear }
                                        PauseAnimation { duration: 600 }
                                        NumberAnimation { to: 0; duration: 300; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                            DIcon {
                                name: "movie"
                                size: 13
                                color: Theme.surfaceVariantText
                            }
                            StyledText {
                                text: (plDelegate.modelData.items ? plDelegate.modelData.items.length : 0)
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceVariantText
                            }
                        }
                    }

                    MouseArea {
                        id: plMouse
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                const pt = plMouse.mapToItem(null, mouse.x, mouse.y);
                                playlistContextMenu.openAt(plDelegate.modelData.name, pt.x, pt.y);
                            } else if (VideoService.playlistSelectionMode || (mouse.modifiers & Qt.ControlModifier)) {
                                VideoService.toggleSelectPlaylist(plDelegate.modelData.name);
                            } else {
                                root.selectedPlaylistObj = plDelegate.modelData;
                            }
                        }
                    }
                }
            }

            // Sub-view: Albums List (when no album selected)
            Flickable {
                id: foldersGridView
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: Theme.spacingM
                topMargin: 72
                contentWidth: width
                contentHeight: albumsColumn.implicitHeight + Theme.spacingM
                clip: true
                visible: root.currentSection === "folders" && root.selectedFolderName === ""

                ColumnLayout {
                    id: albumsColumn
                    width: parent.width
                    spacing: Style.spacingXL

                    // Quick Access Section (only visible when non-empty)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingM
                        visible: root.quickAccessFolders.length > 0

                        RowLayout {
                            spacing: Style.spacingS

                            DIcon {
                                name: "bolt"
                                size: Theme.iconSizeMedium
                                color: Theme.primary
                            }

                            StyledText {
                                text: "Quick Access"
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Theme.fontWeightBold
                                color: Theme.surfaceText
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Style.spacingL

                            Repeater {
                                model: {
                                    const q = (VideoService.searchQuery || "").trim().toLowerCase();
                                    const list = root.quickAccessFolders || [];
                                    return q ? list.filter(c => c.toLowerCase().indexOf(q) !== -1) : list;
                                }
                                delegate: Item {
                                    id: qaFolderDelegate
                                    required property string modelData
                                    readonly property var albumVideos: {
                                        const all = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
                                        return all.filter(v => v.category === qaFolderDelegate.modelData);
                                    }
                                    width: 176
                                    height: 212

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: Style.spacingS

                                        ClippingRectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 176
                                            radius: Style.cornerRadiusM
                                            color: Theme.surfaceContainerHigh
                                            border.color: qaFolderHover.hovered
                                                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.5)
                                                : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                            border.width: 1

                                            scale: qaFolderMouse.pressed ? M3E.tilePressScale : (qaFolderHover.hovered ? 1.02 : 1.0)
                                            Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                                            HoverHandler { id: qaFolderHover }

                                            Grid {
                                                anchors.fill: parent
                                                columns: 2
                                                rows: 2
                                                spacing: 2
                                                readonly property real cellW: Math.floor((width - spacing) / 2)
                                                readonly property real cellH: Math.floor((height - spacing) / 2)

                                                Repeater {
                                                    model: 4
                                                    delegate: ClippingRectangle {
                                                        id: qaCellClip
                                                        width: parent.cellW
                                                        height: parent.cellH
                                                        radius: Style.cornerRadiusXS
                                                        color: Theme.surfaceContainerLowest
                                                        readonly property string thumbPath: {
                                                            const vids = qaFolderDelegate.albumVideos;
                                                            if (!vids || vids.length === 0) return "";
                                                            const v = index < vids.length ? vids[index] : vids[0];
                                                            return (v && v.thumbnail) ? v.thumbnail : "";
                                                        }
                                                        Image {
                                                            anchors.fill: parent
                                                            visible: qaCellClip.thumbPath !== ""
                                                            fillMode: Image.PreserveAspectCrop
                                                            asynchronous: true
                                                            cache: true
                                                            source: qaCellClip.thumbPath !== "" ? ("file://" + qaCellClip.thumbPath) : ""
                                                            sourceSize.width: 180
                                                            sourceSize.height: 180
                                                        }
                                                        DIcon {
                                                            anchors.centerIn: parent
                                                            visible: qaCellClip.thumbPath === ""
                                                            name: "movie"
                                                            size: Style.iconSize
                                                            color: Theme.surfaceVariantText
                                                        }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: qaFolderMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.selectedFolderName = qaFolderDelegate.modelData
                                            }

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 6
                                                width: 28
                                                height: 28
                                                radius: 14
                                                visible: qaFolderHover.hovered || true
                                                color: Theme.withAlpha(Theme.primary, 0.2)
                                                border.color: Theme.primary
                                                border.width: 1

                                                DIcon {
                                                    anchors.centerIn: parent
                                                    name: "keep"
                                                    size: 16
                                                    color: Theme.primary
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.toggleQuickAccessFolder(qaFolderDelegate.modelData)
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: qaFolderDelegate.modelData
                                                font.pixelSize: Theme.fontSizeMedium
                                                font.weight: Font.DemiBold
                                                color: Theme.surfaceText
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: qaFolderDelegate.albumVideos.length + " videos"
                                                font.pixelSize: Theme.fontSizeSmall
                                                color: Theme.surfaceVariantText
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                        }
                                    }
                                }
                            }

                            // Empty album card with (+) to add folder
                            Item {
                                id: foldersAddCard
                                visible: false
                                width: 176
                                height: 176 + 36

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: Style.spacingS

                                    Rectangle {
                                        id: addPreviewBox
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 176
                                        radius: Style.cornerRadiusM
                                        color: addCardHover.hovered
                                            ? Theme.surfaceContainerHighest
                                            : Theme.surfaceContainerHigh
                                        border.color: addCardHover.hovered
                                            ? Theme.primary
                                            : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                        border.width: addCardHover.hovered ? Style.outlineWidth : 1

                                        scale: addCardMouse.pressed ? M3E.tilePressScale : (addCardHover.hovered ? 1.02 : 1.0)

                                        Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                        Behavior on color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                                        Behavior on border.color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }

                                        HoverHandler {
                                            id: addCardHover
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 48
                                            height: 48
                                            radius: Style.cornerRadiusM
                                            color: addCardHover.hovered ? Theme.primaryContainer : Theme.surfaceContainerLowest
                                            border.color: addCardHover.hovered ? Theme.primary : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                            border.width: 1

                                            DIcon {
                                                anchors.centerIn: parent
                                                name: "add"
                                                size: 28
                                                color: addCardHover.hovered ? Theme.primary : Theme.surfaceVariantText
                                            }
                                        }

                                        MouseArea {
                                            id: addCardMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: VideoService.openAddFolderDialog()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Style.spacingXXS

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: "Add Folder"
                                            font.pixelSize: Theme.fontSizeMedium
                                            font.weight: Theme.fontWeightBold
                                            color: addCardHover.hovered ? Theme.primary : Theme.surfaceText
                                            elide: Text.ElideRight
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: "Choose directory"
                                            font.pixelSize: Theme.fontSizeSmall
                                            color: Theme.surfaceVariantText
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Folders Section
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingM

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Style.spacingS

                            DIcon {
                                name: "folder"
                                size: Theme.iconSizeMedium
                                color: Theme.primary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: "Folders"
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Theme.fontWeightBold
                                color: Theme.surfaceText
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Style.spacingL

                            Repeater {
                                model: {
                                    const q = (VideoService.searchQuery || "").trim().toLowerCase();
                                    const list = (VideoService.galleryData && VideoService.galleryData.categories) ? VideoService.galleryData.categories.filter(c => c !== "All") : [];
                                    return q ? list.filter(c => c.toLowerCase().indexOf(q) !== -1) : list;
                                }

                                delegate: Item {
                                    id: folderDelegate
                                    required property string modelData
                                    readonly property var albumVideos: {
                                        const all = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
                                        return all.filter(v => v.category === folderDelegate.modelData);
                                    }
                                    width: 176
                                    height: 212

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: Style.spacingS

                                        ClippingRectangle {
                                            id: albumPreviewBox
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 176
                                            radius: Style.cornerRadiusM
                                            color: Theme.surfaceContainerHigh
                                            border.color: folderHover.hovered
                                                ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.5)
                                                : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                            border.width: 1

                                            scale: folderMouse.pressed ? M3E.tilePressScale : (folderHover.hovered ? 1.02 : 1.0)
                                            Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                                            HoverHandler {
                                                id: folderHover
                                            }

                                            // 2x2 Grid of Previews
                                            Grid {
                                                anchors.fill: parent
                                                columns: 2
                                                rows: 2
                                                spacing: 2

                                                readonly property real cellW: Math.floor((width - spacing) / 2)
                                                readonly property real cellH: Math.floor((height - spacing) / 2)

                                                Repeater {
                                                    model: 4
                                                    delegate: ClippingRectangle {
                                                        id: videoCellClip
                                                        width: parent.cellW
                                                        height: parent.cellH
                                                        radius: Style.cornerRadiusXS
                                                        color: Theme.surfaceContainerLowest

                                                        readonly property string thumbPath: {
                                                            const vids = folderDelegate.albumVideos;
                                                            if (!vids || vids.length === 0) return "";
                                                            const v = index < vids.length ? vids[index] : vids[0];
                                                            return (v && v.thumbnail) ? v.thumbnail : "";
                                                        }

                                                        Image {
                                                            anchors.fill: parent
                                                            visible: videoCellClip.thumbPath !== ""
                                                            fillMode: Image.PreserveAspectCrop
                                                            asynchronous: true
                                                            cache: true
                                                            source: videoCellClip.thumbPath !== "" ? ("file://" + videoCellClip.thumbPath) : ""
                                                            sourceSize.width: 180
                                                            sourceSize.height: 180
                                                        }

                                                        DIcon {
                                                            anchors.centerIn: parent
                                                            visible: videoCellClip.thumbPath === ""
                                                            name: "movie"
                                                            size: Style.iconSize
                                                            color: Theme.surfaceVariantText
                                                        }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: folderMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.selectedFolderName = folderDelegate.modelData
                                            }

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 6
                                                width: 28
                                                height: 28
                                                radius: 14
                                                readonly property bool isPinned: root.quickAccessFolders.indexOf(folderDelegate.modelData) !== -1
                                                visible: folderHover.hovered || isPinned
                                                color: isPinned ? Theme.withAlpha(Theme.primary, 0.2) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
                                                border.color: isPinned ? Theme.primary : Theme.outlineVariant
                                                border.width: 1

                                                DIcon {
                                                    anchors.centerIn: parent
                                                    name: "keep"
                                                    size: 16
                                                    color: parent.isPinned ? Theme.primary : Theme.surfaceText
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.toggleQuickAccessFolder(folderDelegate.modelData)
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: folderDelegate.modelData
                                                font.pixelSize: Theme.fontSizeMedium
                                                font.weight: Font.DemiBold
                                                color: Theme.surfaceText
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: folderDelegate.albumVideos.length + " videos"
                                                font.pixelSize: Theme.fontSizeSmall
                                                color: Theme.surfaceVariantText
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                        }
                                    }
                                }
                            }

                            // Empty album card with (+) to add folder
                            Item {
                                id: albumsAddCard
                                width: 176
                                height: 176 + 36

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: Style.spacingS

                                    Rectangle {
                                        id: albumsAddPreviewBox
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 176
                                        radius: Style.cornerRadiusM
                                        color: albumsAddCardHover.hovered
                                            ? Theme.surfaceContainerHighest
                                            : Theme.surfaceContainerHigh
                                        border.color: albumsAddCardHover.hovered
                                            ? Theme.primary
                                            : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                        border.width: albumsAddCardHover.hovered ? Style.outlineWidth : 1

                                        scale: addCardMouse.pressed ? M3E.tilePressScale : (albumsAddCardHover.hovered ? 1.02 : 1.0)

                                        Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                        Behavior on color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                                        Behavior on border.color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }

                                        HoverHandler {
                                            id: albumsAddCardHover
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 48
                                            height: 48
                                            radius: Style.cornerRadiusM
                                            color: albumsAddCardHover.hovered ? Theme.primaryContainer : Theme.surfaceContainerLowest
                                            border.color: albumsAddCardHover.hovered ? Theme.primary : M3E.stroke(Theme.outlineVariant, M3E.strokeControl)
                                            border.width: 1

                                            DIcon {
                                                anchors.centerIn: parent
                                                name: "add"
                                                size: 28
                                                color: albumsAddCardHover.hovered ? Theme.primary : Theme.surfaceVariantText
                                            }
                                        }

                                        MouseArea {
                                            id: albumsAddCardMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: VideoService.openAddFolderDialog()
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Style.spacingXXS

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: "Add Folder"
                                            font.pixelSize: Theme.fontSizeMedium
                                            font.weight: Theme.fontWeightBold
                                            color: addCardHover.hovered ? Theme.primary : Theme.surfaceText
                                            elide: Text.ElideRight
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: "Choose directory"
                                            font.pixelSize: Theme.fontSizeSmall
                                            color: Theme.surfaceVariantText
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Sub-view: Video Grid (visible in All, or when a folder/playlist is selected)
            Item {
                id: videoGridContainer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                visible: root.currentSection === "all" || root.selectedFolderName !== "" || root.selectedPlaylistObj !== null

                // Loading state
                Item {
                    anchors.centerIn: parent
                    visible: VideoService.isGalleryLoading && (!VideoService.galleryData || !VideoService.galleryData.allVideos || VideoService.galleryData.allVideos.length === 0)

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.spacingM

                        DLoadingIndicator {
                            contained: true
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Scanning video library..."
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceVariantText
                        }
                    }
                }

                // Empty state
                Item {
                    anchors.centerIn: parent
                    visible: !VideoService.isGalleryLoading && root.filteredVideos.length === 0

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.spacingM
                        width: 320

                        DIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "video_library"
                            size: 56
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.4)
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No videos found"
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: "Add folders to scan in Settings -> Library & folders, or open a video directly."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Theme.spacingM

                            DButton {
                                text: "Open Video"
                                iconName: "folder_open"
                                onClicked: VideoService.openFileDialog()
                            }

                            DButton {
                                text: "Manage Folders"
                                iconName: "settings"
                                onClicked: VideoService.settingsOpen = true
                            }
                        }
                    }
                }
                // Video Grid View with equal left/right gaps
                GridView {
                    id: videoGridView
                    readonly property real gridGap: Theme.spacingM
                    readonly property real availW: Math.max(100, mainContentCard.width - Theme.spacingM * 2)
                    readonly property int cols: Math.max(1, Math.floor((availW + gridGap) / (root.gridItemSize + gridGap)))
                    readonly property real actualTileSize: (availW - (cols - 1) * gridGap) / cols

                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingM
                    anchors.top: parent.top
                    anchors.topMargin: Theme.spacingM
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Theme.spacingM
                    width: availW + gridGap
                    topMargin: root.currentSection === "all" ? 68 : 0
                    cellWidth: actualTileSize + gridGap
                    cellHeight: (SettingsData.thumbnailAspectRatio === "rectangle" ? Math.round(actualTileSize * 0.5625) : actualTileSize) + gridGap
                    clip: true
                    maximumFlickVelocity: 4500
                    flickDeceleration: 2200
                    visible: !root.groupByDate && root.filteredVideos.length > 0
                    model: root.filteredVideos

                    Behavior on contentY {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const delta = event.pixelDelta.y !== 0 ? event.pixelDelta.y * 1.8 : (event.angleDelta.y / 120) * 180;
                            const maxY = Math.max(0, videoGridView.contentHeight - videoGridView.height);
                            videoGridView.contentY = Math.max(0, Math.min(maxY, videoGridView.contentY - delta));
                            event.accepted = true;
                        }
                    }

                    delegate: VideoGalleryThumbnail {
                        itemSize: videoGridView.actualTileSize
                        isFirstInGroup: (index % Math.max(1, videoGridView.cols)) === 0
                        isLastInGroup: (index % Math.max(1, videoGridView.cols)) === Math.max(1, videoGridView.cols) - 1 || index === videoGridView.count - 1
                        isMenuOpen: galleryContextMenu.visible && galleryContextMenu.targetPath === modelData.path
                        contextPaths: root.filteredVideos.map(v => v.path)
                        onRightClicked: (fp, fn, wx, wy) => galleryContextMenu.openAt(fp, fn, wx, wy)
                    }

                    displaced: Transition {
                        NumberAnimation { properties: "x,y"; duration: 220; easing.type: Easing.OutCubic }
                    }
                    move: Transition {
                        NumberAnimation { properties: "x,y"; duration: 220; easing.type: Easing.OutCubic }
                    }
                    add: Transition {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
                    }
                    remove: Transition {
                        NumberAnimation { property: "opacity"; to: 0; duration: 150; easing.type: Easing.OutCubic }
                    }
                }

                // Date-Grouped Video View
                DListView {
                    id: groupedVideoList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 76
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    readonly property real gridGap: Theme.spacingM
                    readonly property real innerWidth: Math.max(100, width - Style.spacingS * 2)
                    readonly property int cols: Math.max(1, Math.floor((innerWidth + gridGap) / (root.gridItemSize + gridGap)))
                    readonly property real actualTileSize: Math.max(80, (innerWidth - (cols - 1) * gridGap) / cols)
                    topMargin: 0
                    bottomMargin: 0
                    spacing: 8
                    clip: true
                    fadeEdges: false
                    showScrollBar: true
                    maximumFlickVelocity: 4500
                    flickDeceleration: 2200
                    visible: root.groupByDate && root.filteredVideos.length > 0
                    model: root.groupedVideos

                    delegate: Item {
                        id: grpCol
                        required property var modelData
                        required property int index
                        width: groupedVideoList.width
                        height: grpInnerCol.implicitHeight + Style.spacingS * 2
                        readonly property int selectedInGroupCount: {
                            const items = grpCol.modelData.items;
                            if (!items || items.length === 0) return 0;
                            let c = 0;
                            for (let i = 0; i < items.length; i++) {
                                if (VideoService.isSelected(items[i].path)) c++;
                            }
                            return c;
                        }
                        readonly property bool isGroupSelected: (grpCol.modelData.items && grpCol.modelData.items.length > 0) && selectedInGroupCount === grpCol.modelData.items.length
                        readonly property bool isGroupIndeterminate: (grpCol.modelData.items && grpCol.modelData.items.length > 1) && selectedInGroupCount > 0 && !isGroupSelected
                        readonly property bool showGroupCheckbox: (grpCol.modelData.items && grpCol.modelData.items.length > 0) && (headerHover.hovered || VideoService.selectionMode)

                        // Entire-group selection frame (segmented across adjacent selected groups, matches GalleryTimeline)
                        Rectangle {
                            readonly property bool prevGroupSel: {
                                const m = groupedVideoList.model;
                                const idx = grpCol.index - 1;
                                if (!m || idx < 0 || idx >= m.length) return false;
                                const items = m[idx].items || [];
                                if (items.length === 0) return false;
                                for (let i = 0; i < items.length; i++) {
                                    if (!VideoService.isSelected(items[i].path)) return false;
                                }
                                return true;
                            }
                            readonly property bool nextGroupSel: {
                                const m = groupedVideoList.model;
                                const idx = grpCol.index + 1;
                                if (!m || idx < 0 || idx >= m.length) return false;
                                const items = m[idx].items || [];
                                if (items.length === 0) return false;
                                for (let i = 0; i < items.length; i++) {
                                    if (!VideoService.isSelected(items[i].path)) return false;
                                }
                                return true;
                            }

                            x: 0
                            y: 0
                            width: grpCol.width
                            height: grpCol.height
                            z: -1
                            topLeftRadius: prevGroupSel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                            topRightRadius: prevGroupSel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                            bottomLeftRadius: nextGroupSel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                            bottomRightRadius: nextGroupSel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                            transformOrigin: Item.TopLeft
                            opacity: grpCol.isGroupSelected ? 1.0 : 0.0
                            scale: grpCol.isGroupSelected ? 1.0 : 0.15
                            color: Theme.withAlpha(Theme.primary, 0.14)
                            border.width: 1.5
                            border.color: Theme.withAlpha(Theme.primary, 0.5)

                            Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on scale { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        }

                        Column {
                            id: grpInnerCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: Style.spacingS
                            anchors.rightMargin: Style.spacingS
                            anchors.topMargin: Style.spacingS
                            spacing: Theme.spacingS

                            Item {
                                width: parent.width
                                height: Math.max(dateTitleText.implicitHeight, Style.iconSize)

                                HoverHandler {
                                    id: headerHover
                                }

                                RowLayout {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Style.spacingS

                                    // Calendar icon that animates into Selection Checkbox on hover or selection mode
                                    Item {
                                        width: Style.iconSize
                                        height: Style.iconSize

                                        DIcon {
                                            anchors.centerIn: parent
                                            name: "calendar_today"
                                            size: Style.iconSizeSmall
                                            color: Theme.surfaceVariantText
                                            opacity: grpCol.showGroupCheckbox ? 0.0 : 1.0
                                            scale: grpCol.showGroupCheckbox ? 0.6 : 1.0

                                            Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                            Behavior on scale { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Style.expressiveCurves.standard } }
                                        }

                                        Rectangle {
                                            id: groupCheckBtn
                                            anchors.fill: parent
                                            radius: height / 2
                                            opacity: grpCol.showGroupCheckbox ? 1.0 : 0.0
                                            visible: opacity > 0
                                            color: (grpCol.isGroupSelected || grpCol.isGroupIndeterminate)
                                                ? (groupCheckMouse.containsMouse ? Theme.primaryContainer : Theme.primary)
                                                : (groupCheckMouse.containsMouse ? Theme.withAlpha(Theme.surfaceVariant, 0.45) : Theme.withAlpha(Theme.surfaceVariant, 0.2))
                                            border.color: (grpCol.isGroupSelected || grpCol.isGroupIndeterminate)
                                                ? Theme.primary
                                                : (groupCheckMouse.containsMouse ? Theme.surfaceText : Theme.withAlpha(Theme.surfaceText, 0.6))
                                            border.width: (grpCol.isGroupSelected || grpCol.isGroupIndeterminate) ? 0 : 1.5
                                            scale: grpCol.showGroupCheckbox ? (groupCheckMouse.pressed ? 0.9 : (groupCheckMouse.containsMouse ? 1.1 : 1.0)) : 0.6

                                            Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                            Behavior on color { ColorAnimation { duration: Theme.shortDuration } }
                                            Behavior on border.color { ColorAnimation { duration: Theme.shortDuration } }
                                            Behavior on scale { NumberAnimation { duration: Theme.shortDuration; easing.type: Easing.OutCubic } }

                                            DIcon {
                                                anchors.centerIn: parent
                                                visible: grpCol.isGroupSelected || grpCol.isGroupIndeterminate
                                                name: grpCol.isGroupSelected ? "check" : "remove"
                                                size: Style.iconSizeSmall
                                                color: groupCheckMouse.containsMouse ? Theme.onPrimaryContainer : (Theme.onPrimary || Theme.primaryText)
                                            }

                                            MouseArea {
                                                id: groupCheckMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const items = grpCol.modelData.items || [];
                                                    if (grpCol.isGroupSelected) {
                                                        const next = VideoService.selectedPaths.filter(p => !items.some(it => it.path === p));
                                                        VideoService.selectedPaths = next;
                                                    } else {
                                                        const next = VideoService.selectedPaths.slice();
                                                        for (let i = 0; i < items.length; i++) {
                                                            if (next.indexOf(items[i].path) === -1) next.push(items[i].path);
                                                        }
                                                        VideoService.selectedPaths = next;
                                                    }
                                                }
                                            }
                                            DTooltipHost { target: groupCheckBtn; hoverArea: groupCheckMouse; text: grpCol.isGroupSelected ? "Deselect date" : "Select date"; side: "bottom" }
                                        }
                                    }

                                    StyledText {
                                        id: dateTitleText
                                        text: grpCol.modelData.title
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: Font.DemiBold
                                        color: grpCol.isGroupSelected ? Theme.primary : Theme.surfaceText
                                    }
                                }
                            }

                        Grid {
                            width: parent.width
                            columns: groupedVideoList.cols
                            columnSpacing: groupedVideoList.gridGap
                            rowSpacing: groupedVideoList.gridGap

                            Repeater {
                                model: grpCol.modelData.items
                                delegate: VideoGalleryThumbnail {
                                    itemSize: groupedVideoList.actualTileSize
                                    isFirstInGroup: (index % Math.max(1, groupedVideoList.cols)) === 0
                                    isLastInGroup: (index % Math.max(1, groupedVideoList.cols)) === Math.max(1, groupedVideoList.cols) - 1 || index === grpCol.modelData.items.length - 1
                                    isMenuOpen: galleryContextMenu.visible && galleryContextMenu.targetPath === modelData.path
                                    contextPaths: root.filteredVideos.map(v => v.path)
                                    onRightClicked: (fp, fn, wx, wy) => galleryContextMenu.openAt(fp, fn, wx, wy)
                                }
                            }
                        }
                    }
                }
            }

            }

            // Floating M3E Search Bar + Segmented Buttons (Refresh -> Search -> Filter | Open)
            Item {
                id: searchBarGroup
                    readonly property int expandedSearchWidth: Math.min(340, mainContentCard.width - filterPill.width - openFilePill.width - 64)
                    readonly property int collapsedSearchWidth: 48
                    readonly property bool isCollapsed: {
                        const cy = videoGridView.visible ? videoGridView.contentY
                            : (groupedVideoList.visible ? groupedVideoList.contentY
                            : (foldersGridView.visible ? foldersGridView.contentY : playlistsListView.contentY));
                        return cy > 24 && !searchBoxInput.activeFocus && VideoService.searchQuery === "";
                    }
                    property real pillGap: isCollapsed ? Math.max(2, Math.round(Theme.spacingXS * 0.5)) : Theme.spacingS
                    readonly property real totalWidth: (isCollapsed ? collapsedSearchWidth : expandedSearchWidth) + pillGap + filterPill.width + pillGap + openFilePill.width

                    Behavior on pillGap {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    // In-window backdrop blur behind floating search & pills
                    ShaderEffectSource {
                        id: vSearchBackdropSource
                        readonly property Item backdropItem: videoGridView.visible ? videoGridView : groupedVideoList
                        sourceItem: backdropItem
                        sourceRect: Qt.rect(searchBarGroup.x - backdropItem.x, searchBarGroup.y - backdropItem.y, searchBarGroup.width, searchBarGroup.height)
                        visible: false
                        live: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: vSearchBackdropSource
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 64
                        visible: true
                        z: -1
                    }

                    anchors.top: parent.top
                    anchors.topMargin: 16
                    anchors.right: parent.right
                    anchors.rightMargin: isCollapsed ? (autoPlaylistToggle.showToggle ? (autoPlaylistToggle.width + 24) : 16) : Math.max(16, Math.round((mainContentCard.width - totalWidth) / 2))
                    width: totalWidth
                    height: 48
                    z: 30

                    Behavior on anchors.rightMargin {
                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.OutCubic
                        }
                    }

                    // 1. Search Pill (First)
                    Rectangle {
                        id: searchPill
                        readonly property bool isCollapsed: searchBarGroup.isCollapsed

                        anchors.left: parent.left
                        anchors.top: parent.top
                        width: isCollapsed ? searchBarGroup.collapsedSearchWidth : searchBarGroup.expandedSearchWidth
                        height: 48
                        topLeftRadius: 24
                        bottomLeftRadius: 24
                        topRightRadius: isCollapsed ? 6 : 24
                        bottomRightRadius: isCollapsed ? 6 : 24
                        Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        color: searchBoxInput.activeFocus
                            ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)
                            : ((isCollapsed && vCollapsedMouse.containsMouse) ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.62) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.48))
                        border.color: searchBoxInput.activeFocus ? Theme.primary : ((isCollapsed && vCollapsedMouse.containsMouse) ? Theme.primary : M3E.stroke(Theme.outlineVariant, M3E.strokeSurface))
                        border.width: searchBoxInput.activeFocus ? 2 : 1
                        clip: true

                        Behavior on width {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                        Behavior on border.color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 10
                            spacing: 6

                            DIcon {
                                name: "search"
                                size: 20
                                color: searchBoxInput.activeFocus ? Theme.primary : Theme.surfaceVariantText
                            }

                            TextInput {
                                id: searchBoxInput
                                Layout.fillWidth: true
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                text: VideoService.searchQuery
                                opacity: searchPill.isCollapsed ? 0 : 1
                                visible: !searchPill.isCollapsed
                                onTextChanged: VideoService.searchQuery = text

                                StyledText {
                                    anchors.fill: parent
                                    text: "Search videos..."
                                    color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                                    font.pixelSize: Theme.fontSizeMedium
                                    verticalAlignment: Text.AlignVCenter
                                    visible: !searchBoxInput.text && !searchBoxInput.activeFocus
                                }
                            }

                            DIconButton {
                                visible: !searchPill.isCollapsed && !!searchBoxInput.text
                                iconName: "close"
                                size: "xs"
                                variant: "standard"
                                onClicked: searchBoxInput.text = ""
                            }
                        }

                        MouseArea {
                            id: vCollapsedMouse
                            anchors.fill: parent
                            visible: searchPill.isCollapsed
                            enabled: searchPill.isCollapsed
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: searchBoxInput.forceActiveFocus()
                        }
                    }

                    // 3. Filter Button (Middle - Separate Container)
                    Rectangle {
                        id: filterPill
                        anchors.right: openFilePill.left
                        anchors.rightMargin: searchBarGroup.pillGap
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        height: 48
                        readonly property bool isPillActive: videoFilterDialog.opened || vFilterMouse.pressed || vFilterMouse.containsMouse
                        radius: isPillActive ? 24 : 6
                        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        color: isPillActive ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.48)
                        border.color: isPillActive ? Theme.primary : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.15)
                        border.width: 1
                        scale: vFilterMouse.pressed ? 0.94 : (vFilterMouse.containsMouse ? 1.08 : 1.0)

                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        DRipple {
                            cornerRadius: 6
                            rippleColor: Theme.primary
                            anchors.fill: parent
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: "filter_list"
                            size: 20
                            color: (root.sortOrder !== "newest" || root.dateFilter !== "all" || root.groupByDate) ? Theme.primary : Theme.surfaceText
                        }

                        Rectangle {
                            visible: root.sortOrder !== "newest" || root.dateFilter !== "all"
                            width: 7
                            height: 7
                            radius: 3.5
                            anchors.top: parent.top
                            anchors.topMargin: 8
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            color: Theme.primary
                        }

                        DTooltipHost { anchors.fill: parent; text: "Filter & Sort" }

                        MouseArea {
                            id: vFilterMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: videoFilterDialog.open()
                        }
                    }

                    // 4. Open File Button (Last - Separate Container)
                    Rectangle {
                        id: openFilePill
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        height: 48
                        readonly property bool isPillActive: vOpenMouse.pressed || vOpenMouse.containsMouse
                        topLeftRadius: isPillActive ? 24 : 6
                        bottomLeftRadius: isPillActive ? 24 : 6
                        topRightRadius: 24
                        bottomRightRadius: 24
                        Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        color: vOpenMouse.containsMouse
                            ? Theme.withAlpha(Theme.primary, 0.25)
                            : Theme.withAlpha(Theme.surfaceContainerHigh, 0.48)
                        border.color: vOpenMouse.containsMouse ? Theme.primary : Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.15)
                        border.width: 1
                        scale: vOpenMouse.pressed ? 0.94 : (vOpenMouse.containsMouse ? 1.08 : 1.0)

                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        DRipple {
                            cornerRadius: 24
                            rippleColor: Theme.primary
                            anchors.fill: parent
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: "folder_open"
                            size: 20
                            color: Theme.surfaceText
                        }

                        DTooltipHost { anchors.fill: parent; text: "Open file" }

                        MouseArea {
                            id: vOpenMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: VideoService.openFileDialog()
                        }
                }
        }

        // Top-right Auto Playlist Toggle (same line as searchBarGroup, when inside an album)
        Rectangle {
            id: autoPlaylistToggle
            readonly property bool showToggle: root.currentSection === "folders" && root.selectedFolderName !== ""
            readonly property bool isAuto: (SettingsData.autoPlaylistFolders || []).indexOf(root.selectedFolderName) !== -1
            anchors.top: parent.top
            anchors.topMargin: 22
            anchors.right: parent.right
            anchors.rightMargin: 16
            implicitWidth: autoPlRow.implicitWidth + 20
            height: 36
            z: 30
            radius: isAuto ? 18 : 10
            opacity: showToggle ? 1.0 : 0.0
            scale: showToggle ? 1.0 : 0.90
            visible: opacity > 0.01
            color: isAuto ? Theme.withAlpha(Theme.primary, 0.22) : (autoPlMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHigh, 0.85))
            border.width: 1
            border.color: isAuto ? Theme.primary : (autoPlMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))

            Behavior on opacity { DAnim { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { DAnim { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Behavior on color { DColorAnim { duration: Style.shortDuration } }

            RowLayout {
                id: autoPlRow
                anchors.centerIn: parent
                spacing: 8

                DIcon {
                    name: autoPlaylistToggle.isAuto ? "playlist_add_check" : "playlist_add"
                    size: 16
                    color: autoPlaylistToggle.isAuto ? Theme.primary : Theme.surfaceText
                }

                StyledText {
                    text: "Auto playlist"
                    font.pixelSize: Style.fontSizeSmall
                    font.weight: Font.Medium
                    color: autoPlaylistToggle.isAuto ? Theme.primary : Theme.surfaceText
                }

                // Mini Toggle Switch
                Rectangle {
                    width: 30
                    height: 16
                    radius: 8
                    color: autoPlaylistToggle.isAuto ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.5)
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        x: autoPlaylistToggle.isAuto ? (parent.width - width - 2) : 2
                        color: autoPlaylistToggle.isAuto ? (Theme.onPrimary || "#ffffff") : Theme.surfaceText
                        Behavior on x { DAnim { duration: 160; easing.type: Easing.OutCubic } }
                    }
                }
            }

            MouseArea {
                id: autoPlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const list = (SettingsData.autoPlaylistFolders || []).slice();
                    const idx = list.indexOf(root.selectedFolderName);
                    if (idx >= 0) {
                        list.splice(idx, 1);
                    } else {
                        list.push(root.selectedFolderName);
                        let dir = "";
                        const albs = (VideoService.galleryData && VideoService.galleryData.albums) ? VideoService.galleryData.albums : [];
                        for (let i = 0; i < albs.length; i++) {
                            if (albs[i] && albs[i].name === root.selectedFolderName && albs[i].path) {
                                dir = albs[i].path;
                                break;
                            }
                        }
                        if (!dir) {
                            const vids = root.filteredVideos;
                            if (vids && vids.length > 0 && vids[0].path) {
                                dir = vids[0].path.substring(0, vids[0].path.lastIndexOf("/"));
                            }
                        }
                        if (dir) VideoService.scanSubfoldersForPlaylists(dir);
                    }
                    SettingsData.autoPlaylistFolders = list;
                }
            }
        }

        // Top-left Back Button (same line as searchBarGroup, when inside an album or playlist)
        Rectangle {
            id: backPill
            readonly property bool showBack: root.selectedFolderName !== "" || root.selectedPlaylistObj !== null
            anchors.top: parent.top
            anchors.topMargin: 16
            anchors.left: parent.left
            anchors.leftMargin: 16
            width: 48
            height: 48
            z: 30
            radius: (backMouse.containsMouse || backMouse.pressed) ? 24 : 16
            opacity: showBack ? 1.0 : 0.0
            scale: showBack ? (backMouse.pressed ? 0.94 : 1.0) : 0.88
            visible: opacity > 0.01
            color: backMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
            border.width: 1
            border.color: backMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

            Behavior on opacity { DAnim { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { DAnim { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Behavior on color { DColorAnim { duration: Style.shortDuration } }
            Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

            DIcon {
                anchors.centerIn: parent
                name: "arrow_back"
                size: 20
                color: backMouse.containsMouse ? Theme.primary : Theme.surfaceText
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.selectedFolderName = "";
                    root.selectedPlaylistObj = null;
                }
            }
            DTooltipHost { target: backPill; hoverArea: backMouse; text: "Back"; side: "bottom" }
        }
    // Live Filter & Sort Floating Window (All Videos)
    VideoFilterSortDialog {
        id: videoFilterDialog
        dateFilter: root.dateFilter
        sortOrder: root.sortOrder
        gridItemSize: root.gridItemSize
        groupByDate: root.groupByDate
        includeHidden: root.includeHidden
        onIncludeHiddenToggled: val => root.setViewState({ includeHidden: val })
        onDateFilterSelected: val => root.setViewState({ dateFilter: val })
        onSortOrderSelected: val => root.setViewState({ sortOrder: val })
        onItemSizeSelected: val => root.setViewState({ gridItemSize: val })
        onGroupByDateToggled: val => root.setViewState({ groupByDate: val })
        onResetRequested: {
            root.setViewState({
                dateFilter: "all",
                sortOrder: "newest",
                gridItemSize: 280,
                groupByDate: false,
                includeHidden: false
            });
            SettingsData.thumbnailAspectRatio = "rectangle";
        }
    }

    // New Playlist Modal Dialog
    Rectangle {
        id: newPlaylistDialog
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.4)
        visible: false
        z: 100

        function open() {
            unifiedPlaylistNameInput.text = "";
            visible = true;
            unifiedPlaylistNameInput.forceActiveFocus();
        }

        function close() {
            visible = false;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: newPlaylistDialog.close()
        }

        Rectangle {
            anchors.centerIn: parent
            width: 340
            implicitHeight: plCol.implicitHeight + Theme.spacingL * 2
            radius: Theme.cornerRadiusXL
            color: Theme.foregroundColor(Theme.surfaceContainerHigh, true)
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.3)
            border.width: 1

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                id: plCol
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingM

                StyledText {
                    text: "Create New Playlist"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 20
                    color: Theme.surfaceContainerHighest
                    border.color: unifiedPlaylistNameInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.3)
                    border.width: 1

                    TextInput {
                        id: unifiedPlaylistNameInput
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                        clip: true

                        StyledText {
                            anchors.fill: parent
                            text: "Playlist name..."
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                            font.pixelSize: Theme.fontSizeMedium
                            verticalAlignment: Text.AlignVCenter
                            visible: !unifiedPlaylistNameInput.text && !unifiedPlaylistNameInput.activeFocus
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingM

                    Item { Layout.fillWidth: true }

                    DButton {
                        text: "Cancel"
                        backgroundColor: "transparent"
                        textColor: Theme.primary
                        onClicked: newPlaylistDialog.close()
                    }

                    DButton {
                        text: "Create"
                        backgroundColor: Theme.primary
                        textColor: Theme.onPrimary
                        onClicked: {
                            const name = unifiedPlaylistNameInput.text.trim();
                            if (name) {
                                VideoService.createCustomPlaylist(name);
                                newPlaylistDialog.close();
                            }
                        }
                    }
                }
            }
        }
    }

    // Floating Bottom Selection Bar (matches duxgallery GalleryDock)
    Rectangle {
        id: selectionBar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        anchors.horizontalCenter: parent.horizontalCenter
        z: 120
        visible: opacity > 0.01
        opacity: VideoService.selectionMode ? 1.0 : 0.0
        implicitWidth: selRow.implicitWidth + 16
        implicitHeight: Style.buttonHeightS + 12
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.88)
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)
        border.width: 1

        Behavior on opacity { DAnim { duration: Style.shortDuration; easing.bezierCurve: Style.expressiveCurves.standard } }

        RowLayout {
            id: selRow
            anchors.centerIn: parent
            spacing: 8

            // Selected count pill (click to clear)
            Rectangle {
                implicitWidth: countPillRow.implicitWidth + 16
                implicitHeight: Style.buttonHeightXS
                radius: height / 2
                color: Style.primaryContainer

                RowLayout {
                    id: countPillRow
                    anchors.centerIn: parent
                    spacing: Style.spacingXS

                    DIcon {
                        name: "check_circle"
                        size: Style.chipIconSize
                        color: Style.onPrimaryContainer
                    }
                    StyledText {
                        text: VideoService.selectedPaths.length + " selected"
                        font.pixelSize: Style.fontSizeSmall
                        font.weight: Style.fontWeightMedium
                        color: Style.onPrimaryContainer
                    }
                    DIcon {
                        name: "close"
                        size: Style.iconSizeSmall
                        color: Style.onPrimaryContainer
                        opacity: 0.85
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: VideoService.clearSelection()
                }
            }

            // Divider
            Rectangle {
                implicitWidth: Style.dividerWidth
                implicitHeight: Style.iconSize
                color: Style.outlineVariant
                opacity: 0.30
            }

            // Segmented action buttons (Select All, Play, Trash)
            RowLayout {
                spacing: 4
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8
                readonly property bool isAllSelected: root.filteredVideos.length > 0 && VideoService.selectedPaths.length >= root.filteredVideos.length

                // First: Select All / Deselect All
                Rectangle {
                    id: selAllBtn
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (selAllMouse.containsMouse || selAllMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (selAllMouse.containsMouse || selAllMouse.pressed) ? parent.outerR : parent.innerR
                    color: (parent.isAllSelected || selAllMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: parent.isAllSelected ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon {
                        anchors.centerIn: parent
                        name: parent.parent.isAllSelected ? "deselect" : "select_all"
                        size: 16
                        color: parent.parent.isAllSelected ? Theme.primary : Theme.surfaceText
                    }

                    MouseArea {
                        id: selAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (parent.parent.isAllSelected) VideoService.clearSelection();
                            else VideoService.selectAll(root.filteredVideos.map(v => v.path));
                        }
                    }
                    DTooltipHost { target: selAllBtn; hoverArea: selAllMouse; text: parent.isAllSelected ? "Deselect All" : "Select All"; side: "top" }
                }

                // Mid: Add to Playlist
                Rectangle {
                    id: selPlaylistBtn
                    implicitWidth: Style.buttonHeightXS
                    implicitHeight: Style.buttonHeightXS
                    radius: (selPlaylistMouse.containsMouse || selPlaylistMouse.pressed) ? parent.outerR : parent.innerR
                    color: selPlaylistMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1
                    border.color: selPlaylistMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on radius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    DIcon {
                        anchors.centerIn: parent
                        name: "playlist_add"
                        size: 16
                        color: selPlaylistMouse.containsMouse ? Theme.primary : Theme.surfaceText
                    }

                    MouseArea {
                        id: selPlaylistMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: addToPlaylistPopup.openFor(VideoService.selectedPaths)
                    }
                    DTooltipHost { target: selPlaylistBtn; hoverArea: selPlaylistMouse; text: "Add to Playlist"; side: "top" }
                }

                // Last: Play Selected
                Rectangle {
                    id: selPlayBtn
                    implicitWidth: selPlayRow.implicitWidth + 16
                    implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (selPlayMouse.containsMouse || selPlayMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (selPlayMouse.containsMouse || selPlayMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: selPlayMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    border.width: 1
                    border.color: Theme.primary

                    Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    RowLayout {
                        id: selPlayRow
                        anchors.centerIn: parent
                        spacing: Style.spacingXS

                        DIcon {
                            name: "play_arrow"
                            size: 16
                            color: Theme.onPrimary || "#ffffff"
                        }

                        StyledText {
                            text: "Play"
                            font.pixelSize: Style.fontSizeSmall
                            font.weight: Style.fontWeightMedium
                            color: Theme.onPrimary || "#ffffff"
                        }
                    }

                    MouseArea {
                        id: selPlayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (VideoService.selectedPaths.length > 0) {
                                VideoService.playVideoList(VideoService.selectedPaths, 0);
                                VideoService.clearSelection();
                            }
                        }
                    }
                    DTooltipHost { target: selPlayBtn; hoverArea: selPlayMouse; text: "Play Selected"; side: "top" }
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: VideoService.galleryMode && (VideoService.selectionMode || VideoService.playlistSelectionMode)
        onActivated: {
            if (VideoService.selectionMode) VideoService.clearSelection();
            if (VideoService.playlistSelectionMode) VideoService.clearPlaylistSelection();
        }
    }

    // Floating Bottom Playlist Selection Bar
    Rectangle {
        id: playlistSelectionBar
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        anchors.horizontalCenter: parent.horizontalCenter
        z: 120
        visible: opacity > 0.01
        opacity: VideoService.playlistSelectionMode ? 1.0 : 0.0
        implicitWidth: plSelRow.implicitWidth + 16
        implicitHeight: Style.buttonHeightS + 12
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.88)
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)
        border.width: 1

        Behavior on opacity { DAnim { duration: Style.shortDuration; easing.bezierCurve: Style.expressiveCurves.standard } }

        RowLayout {
            id: plSelRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                implicitWidth: plCountPillRow.implicitWidth + 16
                implicitHeight: Style.buttonHeightXS
                radius: height / 2
                color: Style.primaryContainer

                RowLayout {
                    id: plCountPillRow
                    anchors.centerIn: parent
                    spacing: Style.spacingXS
                    DIcon { name: "check_circle"; size: Style.chipIconSize; color: Style.onPrimaryContainer }
                    StyledText { text: VideoService.selectedPlaylists.length + " selected"; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightMedium; color: Style.onPrimaryContainer }
                    DIcon { name: "close"; size: Style.iconSizeSmall; color: Style.onPrimaryContainer; opacity: 0.85 }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.clearPlaylistSelection() }
            }

            Rectangle { implicitWidth: Style.dividerWidth; implicitHeight: Style.iconSize; color: Style.outlineVariant; opacity: 0.30 }

            RowLayout {
                spacing: 4
                readonly property real outerR: Style.buttonHeightXS / 2
                readonly property real innerR: Theme.cornerRadiusS ?? 8
                readonly property var allPlNames: Object.keys(VideoService.customPlaylists)
                readonly property bool isAllPlSelected: allPlNames.length > 0 && VideoService.selectedPlaylists.length >= allPlNames.length

                Rectangle {
                    id: plSelAllBtn
                    implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (plSelAllMouse.containsMouse || plSelAllMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (plSelAllMouse.containsMouse || plSelAllMouse.pressed) ? parent.outerR : parent.innerR
                    color: (parent.isAllPlSelected || plSelAllMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1; border.color: parent.isAllPlSelected ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    DIcon { anchors.centerIn: parent; name: parent.parent.isAllPlSelected ? "deselect" : "select_all"; size: 16; color: parent.parent.isAllPlSelected ? Theme.primary : Theme.surfaceText }
                    MouseArea {
                        id: plSelAllMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (parent.parent.isAllPlSelected) VideoService.clearPlaylistSelection();
                            else VideoService.selectAllPlaylists(parent.parent.allPlNames);
                        }
                    }
                    DTooltipHost { target: plSelAllBtn; hoverArea: plSelAllMouse; text: plSelAllBtn.parent.isAllPlSelected ? "Deselect All" : "Select All"; side: "top" }
                }

                Rectangle {
                    id: plSelPinBtn
                    readonly property bool allPinned: VideoService.selectedPlaylists.length > 0 && VideoService.selectedPlaylists.every(n => root.quickAccessPlaylists.indexOf(n) !== -1)
                    implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
                    radius: (plSelPinMouse.containsMouse || plSelPinMouse.pressed) ? parent.outerR : parent.innerR
                    color: (allPinned || plSelPinMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1; border.color: allPinned ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    DIcon { anchors.centerIn: parent; name: "keep"; size: 16; color: plSelPinBtn.allPinned ? Theme.primary : Theme.surfaceText }
                    MouseArea {
                        id: plSelPinMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const names = VideoService.selectedPlaylists.slice();
                            if (plSelPinBtn.allPinned) {
                                for (let i = 0; i < names.length; i++) {
                                    if (root.quickAccessPlaylists.indexOf(names[i]) !== -1) root.toggleQuickAccessPlaylist(names[i]);
                                }
                            } else {
                                for (let i = 0; i < names.length; i++) {
                                    if (root.quickAccessPlaylists.indexOf(names[i]) === -1) root.toggleQuickAccessPlaylist(names[i]);
                                }
                            }
                            VideoService.clearPlaylistSelection();
                        }
                    }
                    DTooltipHost { target: plSelPinBtn; hoverArea: plSelPinMouse; text: plSelPinBtn.allPinned ? "Unpin Selected" : "Pin Selected"; side: "top" }
                }

                Rectangle {
                    id: plSelMoveBtn
                    implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
                    radius: (plSelMoveMouse.containsMouse || plSelMoveMouse.pressed) ? parent.outerR : parent.innerR
                    color: plSelMoveMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1; border.color: plSelMoveMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                    DIcon { anchors.centerIn: parent; name: "drive_file_move"; size: 16; color: plSelMoveMouse.containsMouse ? Theme.primary : Theme.surfaceText }
                    MouseArea {
                        id: plSelMoveMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: movePlaylistPopup.openForList(VideoService.selectedPlaylists.slice())
                    }
                    DTooltipHost { target: plSelMoveBtn; hoverArea: plSelMoveMouse; text: "Move Selected"; side: "top" }
                }

                Rectangle {
                    id: plSelDelBtn
                    implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
                    radius: (plSelDelMouse.containsMouse || plSelDelMouse.pressed) ? parent.outerR : parent.innerR
                    color: plSelDelMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.25) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.45)
                    border.width: 1; border.color: plSelDelMouse.containsMouse ? Theme.error : (Theme.outlineMedium ?? Theme.outlineVariant)
                    DIcon { anchors.centerIn: parent; name: "delete"; size: 16; color: plSelDelMouse.containsMouse ? Theme.error : Theme.surfaceText }
                    MouseArea {
                        id: plSelDelMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: deletePlaylistConfirmPopup.openForList(VideoService.selectedPlaylists.slice())
                    }
                    DTooltipHost { target: plSelDelBtn; hoverArea: plSelDelMouse; text: "Delete Selected"; side: "top" }
                }

                Rectangle {
                    id: plSelPlayBtn
                    implicitWidth: plSelPlayRow.implicitWidth + 16; implicitHeight: Style.buttonHeightXS
                    topLeftRadius: (plSelPlayMouse.containsMouse || plSelPlayMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (plSelPlayMouse.containsMouse || plSelPlayMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: plSelPlayMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    border.width: 1; border.color: Theme.primary
                    RowLayout {
                        id: plSelPlayRow; anchors.centerIn: parent; spacing: Style.spacingXS
                        DIcon { name: "play_arrow"; size: 16; color: Theme.onPrimary || "#ffffff" }
                        StyledText { text: "Play"; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightMedium; color: Theme.onPrimary || "#ffffff" }
                    }
                    MouseArea {
                        id: plSelPlayMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const paths = [];
                            const names = VideoService.selectedPlaylists;
                            for (let i = 0; i < names.length; i++) {
                                const list = VideoService.customPlaylists[names[i]] || [];
                                for (let j = 0; j < list.length; j++) {
                                    if (paths.indexOf(list[j]) === -1) paths.push(list[j]);
                                }
                            }
                            if (paths.length > 0) VideoService.playVideoList(paths, 0);
                            VideoService.clearPlaylistSelection();
                        }
                    }
                    DTooltipHost { target: plSelPlayBtn; hoverArea: plSelPlayMouse; text: "Play Selected"; side: "top" }
                }
            }
        }
    }

    // Right-Click Context Menu (matches duxgallery)
    Popup {
        id: galleryContextMenu
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 12
        width: 224
        property string targetPath: ""
        property string targetName: ""

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }

        function openAt(fp, fn, wx, wy) {
            if (visible && targetPath === fp) {
                close();
                return;
            }
            targetPath = fp;
            targetName = fn;
            const localPt = parent ? parent.mapFromItem(null, wx, wy) : Qt.point(wx, wy);
            x = Math.max(8, Math.min(root.width - width - 8, localPt.x));
            y = Math.max(8, Math.min(root.height - height - 8, localPt.y));
            open();
        }

        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainer, 0.90)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
        }

        contentItem: ColumnLayout {
            spacing: 4
            readonly property real outerR: Theme.cornerRadiusXL
            readonly property real innerR: 4

            Repeater {
                model: [
                    { label: "Play", icon: "play_arrow", action: "play", danger: false },
                    { label: "Add to queue", icon: "queue_music", action: "add_to_queue", danger: false },
                    { label: VideoService.isSelected(galleryContextMenu.targetPath) ? "Deselect" : "Select", icon: "check_circle", action: "select", danger: false },
                    { label: "Add to playlist", icon: "playlist_add", action: "add_to_playlist", danger: false },
                    { label: "Copy path", icon: "content_copy", action: "copy", danger: false }
                ]
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === 4
                    Layout.fillWidth: true
                    implicitHeight: 38
                    topLeftRadius: itemMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    topRightRadius: itemMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    bottomLeftRadius: itemMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    bottomRightRadius: itemMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    color: itemMouse.containsMouse
                        ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65))
                        : Theme.withAlpha(Theme.surfaceContainerHigh, 0.35)
                    border.width: 1
                    border.color: itemMouse.containsMouse
                        ? (modelData.danger ? Theme.error : Theme.primary)
                        : Theme.withAlpha(Theme.outlineVariant, 0.20)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        DIcon {
                            name: modelData.icon
                            size: 18
                            color: modelData.danger ? Theme.error : (itemMouse.containsMouse ? Theme.primary : Theme.surfaceText)
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.label
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: modelData.danger ? Theme.error : Theme.surfaceText
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const fp = galleryContextMenu.targetPath;
                            const act = modelData.action;
                            galleryContextMenu.close();
                            if (act === "play") VideoService.playVideoList([fp], 0);
                            else if (act === "add_to_queue") VideoService.addToQueue(fp);
                            else if (act === "select") VideoService.toggleSelect(fp);
                            else if (act === "add_to_playlist") addToPlaylistPopup.openFor([fp]);
                            else if (act === "copy") VideoService.copyText(fp);
                        }
                    }
                }
            }
        }
    }

    // YouTube-style Add to Playlist Popup
    Popup {
        id: addToPlaylistPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 440
        property var targetPaths: []
        onClosed: VideoService.clearSelection()

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }

        function openFor(paths) {
            targetPaths = paths ? paths.slice() : [];
            newPlInput.text = "";
            open();
        }

        function playlistThumb(name) {
            const list = VideoService.customPlaylists[name] || [];
            if (list.length === 0) return "";
            const vids = (VideoService.galleryData && VideoService.galleryData.allVideos) ? VideoService.galleryData.allVideos : [];
            let bestThumb = "";
            let bestMod = -1;
            for (let k = list.length - 1; k >= 0; k--) {
                for (let i = 0; i < vids.length; i++) {
                    if (vids[i] && vids[i].path === list[k] && vids[i].thumbnail) {
                        const mt = vids[i].modTime || 0;
                        if (mt > bestMod) {
                            bestMod = mt;
                            bestThumb = vids[i].thumbnail;
                        }
                        break;
                    }
                }
            }
            return bestThumb;
        }

        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.92)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
        }

        contentItem: ColumnLayout {
            width: subfolderPlaylistPrompt.availableWidth
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "playlist_add"; size: 22; color: Theme.primary }
                StyledText {
                    Layout.fillWidth: true
                    text: "Save to playlist"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Repeater {
                    model: Object.keys(VideoService.customPlaylists)
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        readonly property int totalCount: Object.keys(VideoService.customPlaylists).length
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === totalCount - 1
                        readonly property bool isInList: VideoService.areAllPathsInCustomPlaylist(modelData, addToPlaylistPopup.targetPaths)
                        readonly property bool isPill: isInList || plRowMouse.containsMouse
                        readonly property real pillR: height / 2
                        readonly property string thumb: addToPlaylistPopup.playlistThumb(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 56
                        topLeftRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                        topRightRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                        bottomLeftRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                        bottomRightRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)

                        Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on color { DColorAnim { duration: Style.shortDuration } }
                        Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                        color: isInList
                            ? Theme.withAlpha(Theme.primary, 0.22)
                            : (plRowMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55))
                        border.width: 1
                        border.color: isInList ? Theme.primary : (plRowMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 14
                            spacing: 12

                            ClippingRectangle {
                                width: 52; height: 34; radius: 8
                                color: Theme.surfaceContainer
                                Image {
                                    anchors.fill: parent
                                    source: thumb ? ("file://" + thumb) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready
                                }
                                DIcon {
                                    anchors.centerIn: parent
                                    visible: !thumb
                                    name: "playlist_play"
                                    size: 18
                                    color: isInList ? Theme.primary : Theme.surfaceVariantText
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData
                                    font.pixelSize: Theme.fontSizeMedium - 1
                                    font.weight: Font.Medium
                                    color: isInList ? Theme.primary : Theme.surfaceText
                                    elide: Text.ElideRight
                                }
                                StyledText {
                                    text: ((VideoService.customPlaylists[modelData] || []).length) + " videos"
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    color: Theme.surfaceVariantText
                                }
                            }

                            DIcon {
                                name: isInList ? "check_circle" : "radio_button_unchecked"
                                size: 20
                                color: isInList ? Theme.primary : Theme.surfaceVariantText
                            }
                        }

                        MouseArea {
                            id: plRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: VideoService.togglePathsInCustomPlaylist(modelData, addToPlaylistPopup.targetPaths)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                readonly property real outerR: 20
                readonly property real innerR: 6
                readonly property string trimmedName: newPlInput.text.trim()
                readonly property bool isUniqueName: trimmedName.length > 0 && Object.keys(VideoService.customPlaylists).every(k => k.toLowerCase() !== trimmedName.toLowerCase())

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: newPlInput.activeFocus ? parent.outerR : parent.innerR
                    bottomRightRadius: newPlInput.activeFocus ? parent.outerR : parent.innerR
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: newPlInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)

                    TextInput {
                        id: newPlInput
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        onAccepted: {
                            if (parent.parent.isUniqueName) {
                                VideoService.createCustomPlaylist(parent.parent.trimmedName, addToPlaylistPopup.targetPaths);
                                newPlInput.text = "";
                                addToPlaylistPopup.close();
                            }
                        }

                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "New playlist name..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                            visible: !newPlInput.text && !newPlInput.activeFocus
                        }
                    }
                }

                Rectangle {
                    implicitWidth: createPlRow.implicitWidth + 24
                    implicitHeight: 40
                    topLeftRadius: (parent.isUniqueName && (createPlMouse.containsMouse || createPlMouse.pressed)) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (parent.isUniqueName && (createPlMouse.containsMouse || createPlMouse.pressed)) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    opacity: parent.isUniqueName ? 1.0 : 0.45
                    scale: (parent.isUniqueName && createPlMouse.pressed) ? 0.96 : 1.0
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: (parent.isUniqueName && createPlMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    RowLayout {
                        id: createPlRow
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "add"; size: 16; color: Theme.onPrimary || "#ffffff" }
                        StyledText { text: "Create"; font.pixelSize: Style.fontSizeSmall; font.weight: Style.fontWeightMedium; color: Theme.onPrimary || "#ffffff" }
                    }
                    MouseArea {
                        id: createPlMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.parent.isUniqueName
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            const n = parent.parent.trimmedName;
                            if (n) {
                                VideoService.createCustomPlaylist(n, addToPlaylistPopup.targetPaths);
                                newPlInput.text = "";
                                addToPlaylistPopup.close();
                            }
                        }
                    }
                }
            }
        }
    }

    // Subfolder-to-Playlist Confirmation Popup
    Popup {
        id: subfolderPlaylistPrompt
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        visible: VideoService.subfolderPlaylistPromptOpen
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        property var selectedSubfolders: []
        property string filterText: ""
        onOpened: {
            VideoService.settingsOpen = false;
            filterText = "";
            subFilterInput.text = "";
            selectedSubfolders = [];
        }
        onClosed: if (VideoService.subfolderPlaylistPromptOpen) VideoService.confirmSubfolderPlaylists(false)
        padding: 20
        width: 480

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }

        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.92)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
        }

        contentItem: ColumnLayout {
            width: subfolderPlaylistPrompt.availableWidth
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Rectangle {
                    width: 44; height: 44; radius: 12
                    color: Theme.withAlpha(Theme.primary, 0.14)
                    DIcon { anchors.centerIn: parent; name: "create_new_folder"; size: 22; color: Theme.primary }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    StyledText {
                        Layout.fillWidth: true
                        text: "Create playlists from subfolders?"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.DemiBold
                        color: Theme.surfaceText
                    }
                    RowLayout {
                        spacing: 6
                        StyledText {
                            text: "Found " + VideoService.pendingSubfolderPlaylists.length + " non-empty subfolder(s) in"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.maximumWidth: 180
                            implicitWidth: Math.min(180, rootFolderPillRow.implicitWidth + 14)
                            implicitHeight: 22
                            radius: 11
                            clip: true
                            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
                            RowLayout {
                                id: rootFolderPillRow
                                anchors.fill: parent
                                anchors.leftMargin: 7
                                anchors.rightMargin: 7
                                spacing: 4
                                DIcon { name: "folder"; size: 13; color: Theme.primary }
                                StyledText { Layout.fillWidth: true; text: VideoService.pendingSubfolderRootName; font.pixelSize: Theme.fontSizeSmall - 2; font.weight: Font.Medium; color: Theme.surfaceText; maximumLineCount: 1; elide: Text.ElideRight }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 38
                    radius: 19
                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: subFilterInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        DIcon { name: "search"; size: 16; color: Theme.surfaceVariantText }
                        TextInput {
                            id: subFilterInput
                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceText
                            onTextChanged: subfolderPlaylistPrompt.filterText = text.trim().toLowerCase()
                            StyledText {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Filter subfolders..."
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                                visible: !subFilterInput.text && !subFilterInput.activeFocus
                            }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: subSelCountRow.implicitWidth + 20
                    implicitHeight: 38
                    radius: subfolderPlaylistPrompt.selectedSubfolders.length > 0 ? 19 : 10
                    Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: subfolderPlaylistPrompt.selectedSubfolders.length > 0 ? Theme.withAlpha(Theme.primary, 0.14) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: subfolderPlaylistPrompt.selectedSubfolders.length > 0 ? Theme.withAlpha(Theme.primary, 0.3) : (Theme.outlineMedium ?? Theme.outlineVariant)
                    RowLayout {
                        id: subSelCountRow
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "done_all"; size: 15; color: Theme.primary }
                        StyledText { text: subfolderPlaylistPrompt.selectedSubfolders.length + " selected"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (subfolderPlaylistPrompt.selectedSubfolders.length >= VideoService.pendingSubfolderPlaylists.length) {
                                subfolderPlaylistPrompt.selectedSubfolders = [];
                            } else {
                                subfolderPlaylistPrompt.selectedSubfolders = VideoService.pendingSubfolderPlaylists.map(p => p.name);
                            }
                        }
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(280, count * 54)
                clip: true
                spacing: 2
                model: VideoService.pendingSubfolderPlaylists.filter(p => !subfolderPlaylistPrompt.filterText || p.name.toLowerCase().indexOf(subfolderPlaylistPrompt.filterText) !== -1)
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === ListView.view.count - 1
                    readonly property bool isChecked: subfolderPlaylistPrompt.selectedSubfolders.indexOf(modelData.name) !== -1
                    readonly property bool isPill: isChecked || subRowMouse.containsMouse
                    readonly property real pillR: height / 2
                    width: ListView.view.width
                    height: 52
                    topLeftRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    topRightRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    bottomLeftRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                    bottomRightRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                    color: isChecked
                        ? Theme.withAlpha(Theme.primary, 0.22)
                        : (subRowMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55))
                    border.width: 1
                    border.color: isChecked ? Theme.primary : (subRowMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider))

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        DIcon { name: "playlist_play"; size: 18; color: isChecked ? Theme.primary : Theme.surfaceVariantText }

                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.name
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            elide: Text.ElideMiddle
                        }

                        Rectangle {
                            implicitWidth: subCntTxt.implicitWidth + 12
                            implicitHeight: 22
                            radius: 11
                            color: Theme.withAlpha(Theme.surfaceContainer, 0.9)
                            StyledText { id: subCntTxt; anchors.centerIn: parent; text: modelData.files.length + ""; font.pixelSize: Theme.fontSizeSmall - 2; color: Theme.surfaceVariantText }
                        }

                        DIcon {
                            name: isChecked ? "check_box" : "check_box_outline_blank"
                            size: 20
                            color: isChecked ? Theme.primary : Theme.surfaceVariantText
                        }
                    }

                    MouseArea {
                        id: subRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const next = subfolderPlaylistPrompt.selectedSubfolders.slice();
                            const idx = next.indexOf(modelData.name);
                            if (idx >= 0) next.splice(idx, 1);
                            else next.push(modelData.name);
                            subfolderPlaylistPrompt.selectedSubfolders = next;
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                readonly property real outerR: 20
                readonly property real innerR: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    topLeftRadius: parent.outerR
                    bottomLeftRadius: parent.outerR
                    topRightRadius: (skipSubPlMouse.containsMouse || skipSubPlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (skipSubPlMouse.containsMouse || skipSubPlMouse.pressed) ? parent.outerR : parent.innerR
                    color: skipSubPlMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.error, 0.12)
                    border.width: 1
                    border.color: Theme.error
                    scale: skipSubPlMouse.pressed ? 0.96 : 1.0

                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.error }
                        StyledText { text: "No"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.error }
                    }
                    MouseArea { id: skipSubPlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.confirmSubfolderPlaylists(false) }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    topLeftRadius: (createSubPlMouse.containsMouse || createSubPlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (createSubPlMouse.containsMouse || createSubPlMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: createSubPlMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    border.width: 1
                    border.color: Theme.primary
                    scale: createSubPlMouse.pressed ? 0.96 : 1.0

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { name: "playlist_add"; size: 16; color: Theme.onPrimary || "#ffffff" }
                        StyledText { text: "Create Playlists"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.onPrimary || "#ffffff" }
                        Rectangle {
                            implicitWidth: createCntTxt.implicitWidth + 10
                            implicitHeight: 20
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.22)
                            StyledText { id: createCntTxt; anchors.centerIn: parent; text: subfolderPlaylistPrompt.selectedSubfolders.length + ""; font.pixelSize: Theme.fontSizeSmall - 2; font.weight: Font.Medium; color: Theme.onPrimary || "#ffffff" }
                        }
                    }
                    MouseArea { id: createSubPlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.confirmSubfolderPlaylists(true, subfolderPlaylistPrompt.selectedSubfolders) }
                }
            }
        }
    }

    // Playlist Right-Click Context Menu
    Popup {
        id: playlistContextMenu
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 12
        width: 224
        property string targetPlaylist: ""

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }

        function openAt(name, wx, wy) {
            if (visible && targetPlaylist === name) {
                close();
                return;
            }
            targetPlaylist = name;
            const localPt = parent ? parent.mapFromItem(null, wx, wy) : Qt.point(wx, wy);
            x = Math.max(8, Math.min(root.width - width - 8, localPt.x));
            y = Math.max(8, Math.min(root.height - height - 8, localPt.y));
            open();
        }

        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainer, 0.90)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
        }

        contentItem: ColumnLayout {
            spacing: 4
            readonly property real outerR: Theme.cornerRadiusXL
            readonly property real innerR: 4

            Repeater {
                model: [
                    { label: VideoService.isPlaylistSelected(playlistContextMenu.targetPlaylist) ? "Deselect" : "Select", icon: "check_circle", action: "select", danger: false },
                    { label: root.quickAccessPlaylists.indexOf(playlistContextMenu.targetPlaylist) !== -1 ? "Unpin from Quick Access" : "Pin to Quick Access", icon: "keep", action: "pin", danger: false },
                    { label: "Rename playlist", icon: "edit", action: "rename", danger: false },
                    { label: "Move to playlist", icon: "drive_file_move", action: "move", danger: false },
                    { label: "Set Custom Cover", icon: "image", action: "custom_cover", danger: false },
                    { label: "Delete playlist", icon: "delete", action: "delete", danger: true }
                ]
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === 5
                    Layout.fillWidth: true
                    implicitHeight: 38
                    topLeftRadius: plMenuMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    topRightRadius: plMenuMouse.containsMouse ? parent.outerR : (isFirst ? parent.outerR : parent.innerR)
                    bottomLeftRadius: plMenuMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    bottomRightRadius: plMenuMouse.containsMouse ? parent.outerR : (isLast ? parent.outerR : parent.innerR)
                    color: plMenuMouse.containsMouse
                        ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65))
                        : Theme.withAlpha(Theme.surfaceContainerHigh, 0.35)
                    border.width: 1
                    border.color: plMenuMouse.containsMouse
                        ? (modelData.danger ? Theme.error : Theme.primary)
                        : Theme.withAlpha(Theme.outlineVariant, 0.20)

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        DIcon { name: modelData.icon; size: 18; color: modelData.danger ? Theme.error : (plMenuMouse.containsMouse ? Theme.primary : Theme.surfaceText) }
                        StyledText { Layout.fillWidth: true; text: modelData.label; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: modelData.danger ? Theme.error : Theme.surfaceText }
                    }

                    MouseArea {
                        id: plMenuMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const pl = playlistContextMenu.targetPlaylist;
                            const act = modelData.action;
                            playlistContextMenu.close();
                            if (act === "select") VideoService.toggleSelectPlaylist(pl);
                            else if (act === "pin") root.toggleQuickAccessPlaylist(pl);
                            else if (act === "rename") customCoverPopup.openFor(pl, true);
                            else if (act === "move") movePlaylistPopup.openFor(pl);
                            else if (act === "custom_cover") customCoverPopup.openFor(pl, false);
                            else if (act === "delete") deletePlaylistConfirmPopup.openFor(pl);
                        }
                    }
                }
            }
        }
    }

    // Rename Playlist Popup
    Popup {
        id: renamePlaylistPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 420
        property string oldName: ""
        readonly property int videoCount: (VideoService.customPlaylists[oldName] || []).length
        function openFor(name) {
            oldName = name;
            renamePlInput.text = name;
            open();
            renamePlInput.forceActiveFocus();
        }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.94); border.width: 1; border.color: Theme.withAlpha(Theme.outlineVariant, 0.4) }
        contentItem: ColumnLayout {
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "edit"; size: 22; color: Theme.primary }
                StyledText { Layout.fillWidth: true; text: "Rename playlist"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            StyledText {
                Layout.fillWidth: true
                text: renamePlaylistPopup.oldName + " • " + renamePlaylistPopup.videoCount + (renamePlaylistPopup.videoCount === 1 ? " video" : " videos")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                elide: Text.ElideRight
            }
            Rectangle {
                Layout.fillWidth: true; height: 40; radius: 20
                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1; border.color: renamePlInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 8
                    DIcon { name: "playlist_play"; size: 18; color: Theme.surfaceVariantText }
                    TextInput {
                        id: renamePlInput
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                readonly property real outerR: 20; readonly property real innerR: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (cancelRenameMouse.containsMouse || cancelRenameMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelRenameMouse.containsMouse || cancelRenameMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelRenameMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.error, 0.12)
                    border.width: 1; border.color: Theme.error
                    scale: cancelRenameMouse.pressed ? 0.96 : 1.0
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.error }
                        StyledText { text: "Cancel"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.error }
                    }
                    MouseArea { id: cancelRenameMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: renamePlaylistPopup.close() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: (saveRenameMouse.containsMouse || saveRenameMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (saveRenameMouse.containsMouse || saveRenameMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: saveRenameMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    border.width: 1; border.color: Theme.primary
                    scale: saveRenameMouse.pressed ? 0.96 : 1.0
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "check"; size: 16; color: Theme.onPrimary || "#ffffff" }
                        StyledText { text: "Rename"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.onPrimary || "#ffffff" }
                    }
                    MouseArea {
                        id: saveRenameMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const n = renamePlInput.text.trim();
                            if (n) VideoService.renameCustomPlaylist(renamePlaylistPopup.oldName, n);
                            renamePlaylistPopup.close();
                        }
                    }
                }
            }
        }
    }

    // Delete Playlist Confirmation Popup (keeps files on disk)
    Popup {
        id: deletePlaylistConfirmPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 420
        property string targetName: ""
        property var targetNames: []
        readonly property int videoCount: (VideoService.customPlaylists[targetName] || []).length
        function openFor(name) { targetName = name; targetNames = []; open(); }
        function openForList(names) { targetName = ""; targetNames = names || []; open(); }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.94); border.width: 1; border.color: Theme.withAlpha(Theme.outlineVariant, 0.4) }
        contentItem: ColumnLayout {
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "delete"; size: 22; color: Theme.error }
                StyledText { Layout.fillWidth: true; text: deletePlaylistConfirmPopup.targetNames.length > 1 ? ("Delete " + deletePlaylistConfirmPopup.targetNames.length + " playlists?") : "Delete playlist?"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            StyledText {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: "Your video files on disk will not be deleted."
                font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                readonly property real outerR: 20; readonly property real innerR: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (cancelDelPlMouse.containsMouse || cancelDelPlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelDelPlMouse.containsMouse || cancelDelPlMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelDelPlMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHighest, 0.65)
                    border.width: 1; border.color: Theme.outlineMedium ?? Theme.outlineVariant
                    scale: cancelDelPlMouse.pressed ? 0.96 : 1.0
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.surfaceText }
                        StyledText { text: "Cancel"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText }
                    }
                    MouseArea { id: cancelDelPlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: deletePlaylistConfirmPopup.close() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: (confirmDelPlMouse.containsMouse || confirmDelPlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (confirmDelPlMouse.containsMouse || confirmDelPlMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    color: confirmDelPlMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.25) : Theme.withAlpha(Theme.error, 0.14)
                    border.width: 1; border.color: Theme.error
                    scale: confirmDelPlMouse.pressed ? 0.96 : 1.0
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "delete"; size: 16; color: Theme.error }
                        StyledText { text: "Delete"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.error }
                    }
                    MouseArea {
                        id: confirmDelPlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (deletePlaylistConfirmPopup.targetNames.length > 0) {
                                const names = deletePlaylistConfirmPopup.targetNames;
                                for (let i = 0; i < names.length; i++) VideoService.deleteCustomPlaylist(names[i]);
                                VideoService.clearPlaylistSelection();
                            } else if (deletePlaylistConfirmPopup.targetName) {
                                VideoService.deleteCustomPlaylist(deletePlaylistConfirmPopup.targetName);
                            }
                            deletePlaylistConfirmPopup.close();
                        }
                    }
                }
            }
        }
    }

    // Move to Playlist Popup (with confirmation)
    Popup {
        id: movePlaylistPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        width: 440
        property string sourceName: ""
        property var sourceNames: []
        property string selectedTarget: ""
        readonly property int videoCount: (VideoService.customPlaylists[sourceName] || []).length
        function openFor(name) { sourceName = name; sourceNames = []; selectedTarget = ""; open(); }
        function openForList(names) { sourceName = ""; sourceNames = names || []; selectedTarget = ""; open(); }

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
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "drive_file_move"; size: 22; color: Theme.primary }
                StyledText { Layout.fillWidth: true; text: "Move to playlist"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(280, count * 58)
                clip: true; spacing: 2
                model: Object.keys(VideoService.customPlaylists).filter(k => k !== movePlaylistPopup.sourceName && movePlaylistPopup.sourceNames.indexOf(k) === -1)
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === ListView.view.count - 1
                    readonly property bool isSel: movePlaylistPopup.selectedTarget === modelData
                    readonly property bool isPill: isSel || mvRowMouse.containsMouse
                    readonly property real pillR: height / 2
                    readonly property string thumb: addToPlaylistPopup.playlistThumb(modelData)
                    width: ListView.view.width; height: 56
                    topLeftRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    topRightRadius: isPill ? pillR : (isFirst ? Theme.cornerRadiusL : 6)
                    bottomLeftRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                    bottomRightRadius: isPill ? pillR : (isLast ? Theme.cornerRadiusL : 6)
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }
                    color: isSel ? Theme.withAlpha(Theme.primary, 0.22) : (mvRowMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55))
                    border.width: 1; border.color: isSel ? Theme.primary : (mvRowMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider))
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 12
                        ClippingRectangle {
                            width: 52; height: 34; radius: 8
                            color: Theme.surfaceContainer
                            Image {
                                anchors.fill: parent
                                source: thumb ? ("file://" + thumb) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: thumb !== ""
                            }
                            DIcon {
                                anchors.centerIn: parent
                                name: "playlist_play"
                                size: 18
                                color: Theme.surfaceVariantText
                                visible: thumb === ""
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            StyledText { Layout.fillWidth: true; text: modelData; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: isSel ? Theme.primary : Theme.surfaceText; elide: Text.ElideRight }
                            StyledText { text: ((VideoService.customPlaylists[modelData] || []).length) + " videos"; font.pixelSize: 11; color: Theme.surfaceVariantText }
                        }
                        DIcon { name: isSel ? "check_circle" : "radio_button_unchecked"; size: 18; color: isSel ? Theme.primary : Theme.surfaceVariantText }
                    }
                    MouseArea { id: mvRowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: movePlaylistPopup.selectedTarget = modelData }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                readonly property real outerR: 20; readonly property real innerR: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                    topRightRadius: (cancelMovePlMouse.containsMouse || cancelMovePlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelMovePlMouse.containsMouse || cancelMovePlMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelMovePlMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.error, 0.12)
                    border.width: 1; border.color: Theme.error
                    scale: cancelMovePlMouse.pressed ? 0.96 : 1.0
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.error }
                        StyledText { text: "Cancel"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.error }
                    }
                    MouseArea { id: cancelMovePlMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: movePlaylistPopup.close() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 40
                    topLeftRadius: (confirmMovePlMouse.containsMouse || confirmMovePlMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (confirmMovePlMouse.containsMouse || confirmMovePlMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                    opacity: movePlaylistPopup.selectedTarget !== "" ? 1.0 : 0.45
                    color: confirmMovePlMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.85) : Theme.primary
                    border.width: 1; border.color: Theme.primary
                    scale: confirmMovePlMouse.pressed ? 0.96 : 1.0
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    RowLayout {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "drive_file_move"; size: 16; color: Theme.onPrimary || "#ffffff" }
                        StyledText { text: "Confirm Move"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.onPrimary || "#ffffff" }
                    }
                    MouseArea {
                        id: confirmMovePlMouse; anchors.fill: parent; hoverEnabled: true; enabled: movePlaylistPopup.selectedTarget !== ""
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (movePlaylistPopup.sourceNames.length > 0) {
                                const names = movePlaylistPopup.sourceNames;
                                for (let i = 0; i < names.length; i++) {
                                    VideoService.moveCustomPlaylistVideos(names[i], movePlaylistPopup.selectedTarget);
                                }
                                VideoService.clearPlaylistSelection();
                            } else if (movePlaylistPopup.sourceName) {
                                VideoService.moveCustomPlaylistVideos(movePlaylistPopup.sourceName, movePlaylistPopup.selectedTarget);
                            }
                            movePlaylistPopup.close();
                        }
                    }
                }
            }
        }
    }
}
}

    Popup {
        id: customCoverPopup
        property string targetPlaylist: ""
        property string originalPlaylistName: ""
        property bool showUrlInput: false
        readonly property var playlistVideos: (VideoService.customPlaylists && VideoService.customPlaylists[targetPlaylist]) ? VideoService.customPlaylists[targetPlaylist] : []
        readonly property string currentCover: {
            const c = (targetPlaylist && SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[targetPlaylist]) ? SettingsData.customPlaylistThumbnails[targetPlaylist] : "";
            const raw = c || (targetPlaylist ? addToPlaylistPopup.playlistThumb(targetPlaylist) : "");
            if (!raw) return "";
            return (raw.startsWith("http://") || raw.startsWith("https://") || raw.startsWith("file://")) ? raw : ("file://" + raw);
        }
        readonly property bool isNameDirty: customCoverNameInput.text.trim() !== "" && customCoverNameInput.text.trim() !== targetPlaylist

        function openFor(plName, focusRename) {
            targetPlaylist = plName || "";
            originalPlaylistName = VideoService.getOriginalPlaylistName(targetPlaylist);
            showUrlInput = false;
            coverUrlInput.text = "";
            customCoverNameInput.text = focusRename ? "" : targetPlaylist;
            open();
            if (focusRename) {
                Qt.callLater(() => customCoverNameInput.forceActiveFocus());
            }
        }

        parent: Overlay.overlay
        anchors.centerIn: Overlay.overlay
        width: 400
        modal: true
        focus: true
        padding: 0
        background: Rectangle {
            color: Theme.surfaceContainer
            radius: Theme.cornerRadiusL ?? 16
            border.width: 1
            border.color: Theme.outlineVariant
        }

        contentItem: ColumnLayout {
            spacing: 12

            // Header: Edit Playlist + Reset button
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 18
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                spacing: 10

                DIcon { name: "edit"; size: 20; color: Theme.primary }
                StyledText {
                    Layout.fillWidth: true
                    text: "Edit Playlist"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                }

                Rectangle {
                    implicitWidth: resetPlRow.implicitWidth + 18
                    implicitHeight: 28
                    radius: 14
                    color: resetPlM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: resetPlM.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        id: resetPlRow
                        anchors.centerIn: parent
                        spacing: 4
                        DIcon { name: "restart_alt"; size: 14; color: resetPlM.containsMouse ? Theme.primary : Theme.surfaceVariantText }
                        StyledText { text: "Reset"; font.pixelSize: 12; font.weight: Font.Medium; color: resetPlM.containsMouse ? Theme.primary : Theme.surfaceText }
                    }

                    MouseArea {
                        id: resetPlM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (customCoverPopup.targetPlaylist) {
                                VideoService.setCustomPlaylistThumbnail(customCoverPopup.targetPlaylist, "");
                                if (customCoverPopup.originalPlaylistName && customCoverPopup.targetPlaylist !== customCoverPopup.originalPlaylistName) {
                                    VideoService.renameCustomPlaylist(customCoverPopup.targetPlaylist, customCoverPopup.originalPlaylistName);
                                    customCoverPopup.targetPlaylist = customCoverPopup.originalPlaylistName;
                                }
                                customCoverNameInput.text = customCoverPopup.targetPlaylist;
                                coverUrlInput.text = "";
                                customCoverPopup.showUrlInput = false;
                            }
                        }
                    }
                }
            }

            // YouTube-style stacked playlist card
            Item {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                implicitHeight: Math.round((400 - 40) * 9 / 16) + 10

                // Stacked top layers
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 28
                    height: 16
                    radius: 8
                    color: Qt.alpha(Theme.surfaceContainerHighest, 0.55)
                }
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 14
                    height: 16
                    radius: 10
                    color: Qt.alpha(Theme.surfaceContainerHighest, 0.8)
                }

                // Main 16:9 cover thumbnail
                Rectangle {
                    id: coverPreviewBox
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height - 10
                    radius: 12
                    color: Theme.surfaceContainerHigh
                    clip: true

                    Image {
                        id: coverPreviewImg
                        anchors.fill: parent
                        source: customCoverPopup.currentCover
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: coverPreviewImg
                        source: coverPreviewImg
                        maskEnabled: true
                        maskSource: coverPreviewMask
                        opacity: (customCoverPopup.currentCover !== "" && coverPreviewImg.status === Image.Ready) ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    }

                    DLoadingIndicator {
                        anchors.centerIn: parent
                        visible: customCoverPopup.currentCover !== "" && coverPreviewImg.status === Image.Loading
                    }

                    Rectangle {
                        id: coverPreviewMask
                        anchors.fill: parent
                        radius: 12
                        layer.enabled: true
                        visible: false
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: "playlist_play"
                        size: 48
                        color: Theme.surfaceVariantText
                        visible: customCoverPopup.currentCover === ""
                    }

                    // Bottom-right video count badge (themed pill)
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        height: 26
                        width: countRow.implicitWidth + 16
                        radius: 13
                        color: Qt.alpha(Theme.surfaceContainerHighest, 0.82)
                        border.width: 1
                        border.color: Qt.alpha(Theme.outlineVariant, 0.4)

                        RowLayout {
                            id: countRow
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "playlist_play"; size: 14; color: Theme.surfaceText }
                            StyledText {
                                text: customCoverPopup.playlistVideos.length + " videos"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }
                        }
                    }

                    // Custom grouped 2-button overlay on thumbnail (top-right)
                    RowLayout {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 8
                        spacing: 4

                        readonly property int btnH: 32
                        readonly property real outerR: btnH / 2
                        readonly property real innerR: Theme.cornerRadiusS ?? 8

                        Rectangle {
                            implicitWidth: linkBtnRow.implicitWidth + 20
                            implicitHeight: parent.btnH
                            topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                            topRightRadius: linkBtnM.containsMouse ? parent.outerR : parent.innerR
                            bottomRightRadius: linkBtnM.containsMouse ? parent.outerR : parent.innerR
                            Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            color: linkBtnM.containsMouse ? Theme.withAlpha(Theme.primary, 0.35) : Qt.alpha(Theme.surfaceContainerHighest, 0.82)
                            border.width: 1
                            border.color: linkBtnM.containsMouse ? Theme.primary : Qt.alpha(Theme.outlineVariant, 0.4)
                            RowLayout {
                                id: linkBtnRow
                                anchors.centerIn: parent
                                spacing: 5
                                DIcon { name: "link"; size: 15; color: linkBtnM.containsMouse ? Theme.primary : Theme.surfaceText }
                                StyledText { text: "Image Link"; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.surfaceText }
                            }
                            MouseArea {
                                id: linkBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    customCoverPopup.showUrlInput = true;
                                    coverUrlInput.forceActiveFocus();
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: localBtnRow.implicitWidth + 20
                            implicitHeight: parent.btnH
                            topLeftRadius: localBtnM.containsMouse ? parent.outerR : parent.innerR
                            bottomLeftRadius: localBtnM.containsMouse ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                            Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            color: localBtnM.containsMouse ? Theme.withAlpha(Theme.primary, 0.35) : Qt.alpha(Theme.surfaceContainerHighest, 0.82)
                            border.width: 1
                            border.color: localBtnM.containsMouse ? Theme.primary : Qt.alpha(Theme.outlineVariant, 0.4)
                            RowLayout {
                                id: localBtnRow
                                anchors.centerIn: parent
                                spacing: 5
                                DIcon { name: "folder_open"; size: 15; color: localBtnM.containsMouse ? Theme.primary : Theme.surfaceText }
                                StyledText { text: "Select Local"; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.surfaceText }
                            }
                            MouseArea {
                                id: localBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    customCoverPopup.close();
                                    VideoService.openCoverImageDialogRequested(customCoverPopup.targetPlaylist);
                                }
                            }
                        }
                    }
                }
            }

            // Playlist title (editable) & metadata below thumbnail
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.bottomMargin: customCoverPopup.showUrlInput ? 0 : 18
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: customCoverPopup.isNameDirty ? 4 : 0
                    Behavior on spacing { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    readonly property real outerR: 18
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: customCoverPopup.isNameDirty ? parent.innerR : parent.outerR
                        bottomRightRadius: customCoverPopup.isNameDirty ? parent.innerR : parent.outerR
                        Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: customCoverNameInput.activeFocus ? Theme.primary : Theme.outlineVariant

                        DIcon {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            name: "edit"
                            size: 16
                            color: customCoverNameInput.activeFocus ? Theme.primary : Theme.surfaceVariantText
                        }

                        TextInput {
                            id: customCoverNameInput
                            anchors.fill: parent
                            anchors.leftMargin: 34
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            font.family: Theme.fontFamily
                            clip: true
                            selectByMouse: true
                            onAccepted: {
                                const newName = customCoverNameInput.text.trim();
                                if (newName !== "" && newName !== customCoverPopup.targetPlaylist) {
                                    VideoService.renameCustomPlaylist(customCoverPopup.targetPlaylist, newName);
                                    customCoverPopup.targetPlaylist = newName;
                                }
                                customCoverPopup.close();
                            }

                            StyledText {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: customCoverPopup.originalPlaylistName
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeMedium
                                visible: customCoverNameInput.text === ""
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: customCoverPopup.isNameDirty ? (saveNameRow.implicitWidth + 24) : 0
                        implicitHeight: 36
                        clip: true
                        opacity: customCoverPopup.isNameDirty ? 1.0 : 0.0
                        visible: implicitWidth > 0
                        topLeftRadius: saveNameBtnM.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: saveNameBtnM.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        color: Theme.primary

                        RowLayout {
                            id: saveNameRow
                            anchors.centerIn: parent
                            spacing: 5
                            DIcon { name: "check"; size: 15; color: Theme.onPrimary }
                            StyledText {
                                text: "Save"
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.onPrimary
                            }
                        }

                        MouseArea {
                            id: saveNameBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: customCoverPopup.isNameDirty
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                const newName = customCoverNameInput.text.trim();
                                if (newName !== "" && newName !== customCoverPopup.targetPlaylist) {
                                    VideoService.renameCustomPlaylist(customCoverPopup.targetPlaylist, newName);
                                    customCoverPopup.targetPlaylist = newName;
                                }
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                Layout.bottomMargin: 18
                implicitHeight: customCoverPopup.showUrlInput ? 40 : 0
                opacity: customCoverPopup.showUrlInput ? 1.0 : 0.0
                visible: implicitHeight > 0
                clip: true

                Behavior on implicitHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    readonly property real outerR: 20
                    readonly property real innerR: Theme.cornerRadiusS ?? 8

                    // First: URL TextInput container
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: parent.innerR; bottomRightRadius: parent.innerR
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: coverUrlInput.activeFocus ? Theme.primary : Theme.outlineVariant

                        DIcon {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            name: "link"
                            size: 16
                            color: coverUrlInput.activeFocus ? Theme.primary : Theme.surfaceVariantText
                        }

                        TextInput {
                            id: coverUrlInput
                            anchors.fill: parent
                            anchors.leftMargin: 34
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            font.family: Theme.fontFamily
                            clip: true
                            selectByMouse: true
                            onAccepted: {
                                const u = text.trim();
                                if (u !== "" && customCoverPopup.targetPlaylist) {
                                    VideoService.setCustomPlaylistThumbnail(customCoverPopup.targetPlaylist, u);
                                    customCoverPopup.close();
                                }
                            }

                            StyledText {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "https://example.com/cover.jpg"
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeSmall
                                visible: coverUrlInput.text === "" && !coverUrlInput.activeFocus
                            }
                        }
                    }

                    // Last: Apply button
                    Rectangle {
                        id: applyCoverUrlBtn
                        implicitWidth: applyCoverRow.implicitWidth + 24
                        Layout.fillHeight: true
                        topLeftRadius: applyCoverM.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: applyCoverM.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                        color: coverUrlInput.text.trim() !== ""
                            ? (applyCoverM.containsMouse ? Qt.lighter(Theme.primary, 1.1) : Theme.primary)
                            : Theme.surfaceContainerHighest
                        opacity: coverUrlInput.text.trim() !== "" ? 1.0 : 0.5

                        RowLayout {
                            id: applyCoverRow
                            anchors.centerIn: parent
                            spacing: 5
                            DIcon { name: "check"; size: 15; color: coverUrlInput.text.trim() !== "" ? Theme.onPrimary : Theme.surfaceVariantText }
                            StyledText {
                                text: "Apply"
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: coverUrlInput.text.trim() !== "" ? Theme.onPrimary : Theme.surfaceVariantText
                            }
                        }

                        MouseArea {
                            id: applyCoverM
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: coverUrlInput.text.trim() !== ""
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                const u = coverUrlInput.text.trim();
                                if (u !== "" && customCoverPopup.targetPlaylist) {
                                    VideoService.setCustomPlaylistThumbnail(customCoverPopup.targetPlaylist, u);
                                    customCoverPopup.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    FileDialog {
        id: coverImageModal
        title: "Select Cover Image"
        nameFilters: ["Image files (*.png *.jpg *.jpeg *.webp *.avif)"]
        onAccepted: {
            const path = selectedFile.toString().replace(/^file:\/\//, "");
            if (path && customCoverPopup.targetPlaylist) {
                VideoService.setCustomPlaylistThumbnail(customCoverPopup.targetPlaylist, path);
            }
        }
    }
}
