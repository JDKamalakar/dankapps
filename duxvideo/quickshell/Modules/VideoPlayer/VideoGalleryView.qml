import QtQuick
import QtQuick.Dialogs
import QtQuick
import QtQuick.Controls
import QtQuick
import QtQuick.Layouts
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import Quickshell.Io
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
    readonly property bool effectiveSidebarFloating: SettingsData.sidebarFloating || (SettingsData.ottPlaylistUi && currentSection === "playlists" && selectedPlaylistObj !== null)
    onEffectiveSidebarFloatingChanged: {
        if (effectiveSidebarFloating && SettingsData.ottPlaylistUi && currentSection === "playlists" && selectedPlaylistObj !== null) {
            sidebar._floatingRevealed = false;
        }
    }
    onSelectedPlaylistObjChanged: { VideoService.clearSelection(); VideoService.clearPlaylistSelection(); }

    function handleEscape() {
        if (VideoService.selectionMode) {
            VideoService.clearSelection();
            return true;
        }
        if (VideoService.playlistSelectionMode) {
            VideoService.clearPlaylistSelection();
            return true;
        }
        if (root.currentSection === "playlists" && root.selectedPlaylistObj !== null) {
            root.selectedPlaylistObj = null;
            return true;
        }
        if (root.currentSection === "folders" && root.selectedFolderName !== "") {
            root.selectedFolderName = "";
            return true;
        }
        return false;
    }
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
    function resolvePlaylistCover(plName, fallbackThumb) {
        const thumbs = SettingsData.customPlaylistThumbnails || {};
        if (plName && thumbs[plName]) return thumbs[plName];
        const meta = (plName && SettingsData.playlistMetadata) ? SettingsData.playlistMetadata[plName] : null;
        if (meta) {
            if (meta.useFirstVideoThumb) return fallbackThumb || "";
            const isHorizontal = SettingsData.thumbnailAspectRatio === "rectangle";
            if (isHorizontal) {
                const media = meta.media;
                if (media && typeof media.length === "number") {
                    for (let i = 0; i < media.length; i++) {
                        const m = media[i];
                        if (!m || !m.image) continue;
                        if (m.width && m.height && m.width > m.height) return m.image;
                        const t = (m.type || "").toLowerCase();
                        const n = (m.name || "").toLowerCase();
                        if (/banner|backdrop|background|fanart|landscape|still|trailer|wallpaper/.test(t) || /banner|backdrop|background|fanart|landscape/.test(n)) {
                            return m.image;
                        }
                    }
                }
                if (meta.coverUrl) return meta.coverUrl;
                return fallbackThumb || "";
            } else {
                if (meta.coverUrl) return meta.coverUrl;
                return fallbackThumb || "";
            }
        }
        return fallbackThumb || "";
    }

    function isUsingPosterCover(plName) {
        const thumbs = SettingsData.customPlaylistThumbnails || {};
        if (plName && thumbs[plName]) return false;
        const meta = (plName && SettingsData.playlistMetadata) ? SettingsData.playlistMetadata[plName] : null;
        if (!meta || meta.useFirstVideoThumb || !meta.coverUrl) return false;
        if (SettingsData.thumbnailAspectRatio !== "rectangle") return false;
        return root.resolvePlaylistCover(plName, "") === meta.coverUrl;
    }

    function setPlaylistCoverPosY(plName, posY) {
        if (!plName) return;
        const clamped = Math.max(0.0, Math.min(1.0, posY));
        const next = Object.assign({}, SettingsData.playlistMetadata || {});
        next[plName] = Object.assign({}, next[plName] || {}, { coverPosY: clamped });
        SettingsData.playlistMetadata = next;
    }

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
        readonly property bool isHandleLayout: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle"
        readonly property bool layoutAllowsHeader: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated"
        implicitHeight: layoutAllowsHeader ? headerContent.implicitHeight : (isHandleLayout ? 16 : 0)
        visible: layoutAllowsHeader || isHandleLayout
        color: "transparent"
        z: 20

        DWindowHeader {
            id: headerContent
            anchors.fill: parent
            visible: galleryHeader.layoutAllowsHeader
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
            visible: root.effectiveSidebarFloating && sidebar._floatingRevealed
            onPressed: mouse => {
                sidebar._floatingRevealed = false;
                mouse.accepted = false;
            }
        }

        Item {
            id: sidebar
            z: 50
            property bool _floatingRevealed: true
            readonly property bool _isHidden: root.effectiveSidebarFloating && !_floatingRevealed
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: root.effectiveSidebarFloating ? (_isHidden ? 16 : videoPrimaryNav.railWidth + Theme.spacingM * 2 + Theme.spacingS) : videoPrimaryNav.railWidth

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            HoverHandler {
                id: videoSidebarHover
                onHoveredChanged: {
                    if (hovered) {
                        sidebar._floatingRevealed = true;
                        videoHideTimer.stop();
                    } else if (root.effectiveSidebarFloating) {
                        videoHideTimer.restart();
                    }
                }
            }

            Timer {
                id: videoHideTimer
                interval: SettingsData.sidebarAutoHideMs || 1500
                onTriggered: {
                    if (root.effectiveSidebarFloating && !videoSidebarHover.hovered)
                        sidebar._floatingRevealed = false;
                }
            }

            Rectangle {
                id: floatingSidebarPill
                anchors.right: parent.right
                anchors.rightMargin: sidebar._isHidden ? 6 : (Theme.spacingS + 5)
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 76
                radius: 1.5
                color: Theme.primary
                opacity: root.effectiveSidebarFloating ? (sidebar._isHidden ? 0.78 : 0.42) : 0.0
                visible: opacity > 0.01
                z: 6
                Behavior on anchors.rightMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }

            Rectangle {
                id: floatingSidebarBg
                opacity: (root.effectiveSidebarFloating && !sidebar._isHidden) ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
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
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                anchors.fill: parent
                anchors.topMargin: Theme.spacingM + (root.effectiveSidebarFloating ? 12 : 0)
                anchors.bottomMargin: Theme.spacingM + (root.effectiveSidebarFloating ? 12 : 0)
                anchors.leftMargin: root.effectiveSidebarFloating ? Theme.spacingL : Theme.spacingM
                anchors.rightMargin: root.effectiveSidebarFloating ? Theme.spacingL : 0
                Behavior on anchors.topMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on anchors.bottomMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on anchors.leftMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on anchors.rightMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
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
                        { icon: "movie", text: "All Videos", accent: "blue" },
                        { icon: "playlist_play", text: "Playlists", accent: "purple" },
                        { icon: "collections_bookmark", text: "Albums", accent: "teal" }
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
                            items.push({ icon: "folder", text: root.quickAccessFolders[i], accent: "amber" });
                        }
                        for (let j = 0; j < root.quickAccessPlaylists.length; j++) {
                            items.push({ icon: "playlist_play", text: root.quickAccessPlaylists[j], accent: "purple" });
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
                    model: [{ icon: "settings", text: "Settings", accent: "blue" }]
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
            anchors.left: parent.left
            anchors.leftMargin: root.effectiveSidebarFloating ? (Theme.spacingM + 4) : (videoPrimaryNav.railWidth + Theme.spacingM)
            Behavior on anchors.leftMargin { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            anchors.top: parent.top
            anchors.topMargin: (!SettingsData.windowTitleBars && SettingsData.windowLayout === "handle") ? 0 : Theme.spacingM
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
                readonly property bool isActiveView: root.currentSection === "playlists" && !root.selectedPlaylistObj
                opacity: isActiveView ? 1.0 : 0.0
                visible: opacity > 0.01
                transform: Translate { y: playlistsListView.isActiveView ? 0 : 14; Behavior on y { DAnim { duration: 220; easing.type: Easing.OutCubic } } }
                Behavior on opacity { DAnim { duration: 200; easing.type: Easing.OutCubic } }
                model: {
                    const q = (VideoService.searchQuery || "").trim().toLowerCase();
                    const allKeys = Object.keys(VideoService.customPlaylists);
                    if (!SettingsData.ottPlaylistUi) {
                        return allKeys
                            .filter(k => !q || k.toLowerCase().indexOf(q) !== -1)
                            .map(k => ({ name: k, items: VideoService.customPlaylists[k] || [], seasonCount: 0 }));
                    }
                    const metaMap = SettingsData.playlistMetadata || {};
                    const visited = new Set();
                    const result = [];
                    for (let i = 0; i < allKeys.length; i++) {
                        const k = allKeys[i];
                        if (visited.has(k)) continue;
                        const m = metaMap[k];
                        const linked = [];
                        if (m && m.seasons && typeof m.seasons.length === "number") {
                            for (let s = 0; s < m.seasons.length; s++) {
                                const lp = m.seasons[s].linkedPlaylist;
                                if (lp && VideoService.customPlaylists[lp] !== undefined && linked.indexOf(lp) === -1) {
                                    linked.push(lp);
                                }
                            }
                        }
                        if (linked.length > 1) {
                            if (linked.indexOf(k) === -1) linked.unshift(k);
                            let rep = linked[0];
                            if (m && m.seasons) {
                                for (let s = 0; s < m.seasons.length; s++) {
                                    if (m.seasons[s].linkedPlaylist && linked.indexOf(m.seasons[s].linkedPlaylist) !== -1) {
                                        rep = m.seasons[s].linkedPlaylist;
                                        break;
                                    }
                                }
                            }
                            for (let j = 0; j < linked.length; j++) visited.add(linked[j]);
                            const matchesQ = !q || linked.some(n => n.toLowerCase().indexOf(q) !== -1) || ((metaMap[rep] && metaMap[rep].title || "").toLowerCase().indexOf(q) !== -1);
                            if (matchesQ) {
                                result.push({ name: rep, items: VideoService.customPlaylists[rep] || [], seasonCount: linked.length });
                            }
                        } else {
                            visited.add(k);
                            if (!q || k.toLowerCase().indexOf(q) !== -1) {
                                result.push({ name: k, items: VideoService.customPlaylists[k] || [], seasonCount: 0 });
                            }
                        }
                    }
                    return result;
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
                                        readonly property bool isPlSelected: VideoService.isPlaylistSelected(qaPlDelegate.modelData.name)
                                        readonly property bool isPlMenuOpen: playlistContextMenu.visible && playlistContextMenu.targetPlaylist === qaPlDelegate.modelData.name

                                        ClippingRectangle {
                                            id: qaPlCardFrame
                                            width: parent.width
                                            height: playlistsListView.cardH
                                            radius: Theme.cornerRadiusL
                                            color: parent.isPlSelected
                                                ? Theme.withAlpha(Theme.primary, qaPlCardMouse.containsMouse ? 0.42 : 0.34)
                                                : (parent.isPlMenuOpen ? Theme.withAlpha(Theme.primary, 0.42) : (qaPlCardMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh))
                                            border.color: (qaPlCardMouse.containsMouse || parent.isPlSelected || parent.isPlMenuOpen) ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.25)
                                            border.width: (qaPlCardMouse.containsMouse || parent.isPlSelected || parent.isPlMenuOpen) ? 1.5 : 1

                                            ClippingRectangle {
                                                anchors.fill: parent
                                                anchors.margins: (qaPlCardFrame.parent.isPlSelected || qaPlCardFrame.parent.isPlMenuOpen) ? 10 : 0
                                                radius: (qaPlCardFrame.parent.isPlSelected || qaPlCardFrame.parent.isPlMenuOpen) ? Style.cornerRadiusM : Theme.cornerRadiusL
                                                color: "transparent"
                                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                                                Image {
                                                    id: qaPlCoverImg
                                                    anchors.fill: parent
                                                    readonly property string resolvedThumb: root.resolvePlaylistCover(qaPlDelegate.modelData.name, (qaPlDelegate.plVideos.length > 0 && qaPlDelegate.plVideos[0].thumbnail) ? qaPlDelegate.plVideos[0].thumbnail : "")
                                                    visible: resolvedThumb !== ""
                                                    source: resolvedThumb ? ((resolvedThumb.startsWith("http://") || resolvedThumb.startsWith("https://") || resolvedThumb.startsWith("file://")) ? resolvedThumb : ("file://" + resolvedThumb)) : ""
                                                    fillMode: Image.Stretch
                                                    asynchronous: true
                                                }

                                                DIcon {
                                                    anchors.centerIn: parent
                                                    visible: qaPlCoverImg.resolvedThumb === ""
                                                    name: "playlist_play"
                                                    size: 36
                                                    color: Theme.withAlpha(Theme.primary, 0.7)
                                                }
                                            }

                                            // Top-left Selection Check Badge
                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.margins: (qaPlCardFrame.parent.isPlSelected || qaPlCardFrame.parent.isPlMenuOpen) ? 14 : 8
                                                width: 22; height: 22; radius: 11
                                                z: 2
                                                visible: VideoService.playlistSelectionMode || qaPlCardMouse.containsMouse
                                                color: qaPlCardFrame.parent.isPlSelected ? Theme.primary : Qt.rgba(0, 0, 0, 0.55)
                                                border.color: qaPlCardFrame.parent.isPlSelected ? Theme.primary : Qt.rgba(1, 1, 1, 0.7)
                                                border.width: 1.5
                                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                                DIcon { anchors.centerIn: parent; visible: qaPlCardFrame.parent.isPlSelected; name: "check"; size: 13; color: Theme.onPrimary || "#ffffff" }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.toggleSelectPlaylist(qaPlDelegate.modelData.name) }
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
                                            } else if (VideoService.playlistSelectionMode || (mouse.modifiers & Qt.ControlModifier)) {
                                                VideoService.toggleSelectPlaylist(qaPlDelegate.modelData.name);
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
                                    readonly property bool isPosterMode: root.isUsingPosterCover(plDelegate.modelData.name)
                                    readonly property var plMetaObj: (SettingsData.playlistMetadata && SettingsData.playlistMetadata[plDelegate.modelData.name]) ? SettingsData.playlistMetadata[plDelegate.modelData.name] : null
                                    readonly property real savedPosY: (plMetaObj && typeof plMetaObj.coverPosY === "number") ? plMetaObj.coverPosY : 0.5
                                    readonly property real natRatio: (implicitWidth > 0 && implicitHeight > 0) ? (implicitHeight / implicitWidth) : 1.0
                                    readonly property real scaledH: Math.max(parent.height, parent.width * natRatio)
                                    x: 0
                                    width: parent.width
                                    height: (isPosterMode && status === Image.Ready) ? scaledH : parent.height
                                    y: (isPosterMode && status === Image.Ready) ? Math.max(parent.height - height, Math.min(0, -(height - parent.height) * savedPosY)) : 0
                                    readonly property string resolvedThumb: root.resolvePlaylistCover(plDelegate.modelData.name, (plDelegate.plVideos.length > 0 && plDelegate.plVideos[0].thumbnail) ? plDelegate.plVideos[0].thumbnail : "")
                                    visible: opacity > 0
                                    opacity: (resolvedThumb !== "" && status === Image.Ready) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                    source: resolvedThumb ? ((resolvedThumb.startsWith("http://") || resolvedThumb.startsWith("https://") || resolvedThumb.startsWith("file://")) ? resolvedThumb : ("file://" + resolvedThumb)) : ""
                                    fillMode: isPosterMode ? Image.PreserveAspectFit : Image.Stretch
                                    horizontalAlignment: Image.AlignHCenter
                                    verticalAlignment: Image.AlignVCenter
                                    asynchronous: true
                                }

                                // Reposition poster handle (shown on hover when using vertical poster in horizontal mode)
                                Rectangle {
                                    id: reposHandle
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    z: 5
                                    visible: plCardCoverImg.isPosterMode && plCardCoverImg.status === Image.Ready && (plMouse.containsMouse || reposDrag.pressed || reposDrag.containsMouse)
                                    width: 28; height: 28; radius: 14
                                    color: reposDrag.pressed ? Theme.primary : Theme.withAlpha(Theme.surfaceContainerHigh, 0.88)
                                    border.width: 1
                                    border.color: reposDrag.pressed ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.5)
                                    DIcon {
                                        anchors.centerIn: parent
                                        name: "open_with"
                                        size: 14
                                        color: reposDrag.pressed ? (Theme.onPrimary || "#ffffff") : Theme.surfaceText
                                    }
                                    MouseArea {
                                        id: reposDrag
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        property real startY: 0
                                        property real startPosY: 0.5
                                        onPressed: mouse => {
                                            startY = mapToItem(null, mouse.x, mouse.y).y;
                                            startPosY = plCardCoverImg.savedPosY;
                                        }
                                        onPositionChanged: mouse => {
                                            if (!pressed) return;
                                            const range = plCardCoverImg.height - plCardCoverImg.parent.height;
                                            if (range <= 1) return;
                                            const curY = mapToItem(null, mouse.x, mouse.y).y;
                                            const delta = curY - startY;
                                            root.setPlaylistCoverPosY(plDelegate.modelData.name, startPosY - (delta / range));
                                        }
                                    }
                                    DTooltipHost { target: reposHandle; hoverArea: reposDrag; text: "Drag to reposition poster"; side: "left" }
                                }

                                DLoadingIndicator {
                                    anchors.centerIn: parent
                                    visible: plCardCoverImg.resolvedThumb !== "" && plCardCoverImg.status === Image.Loading
                                }

                                DIcon {
                                    anchors.centerIn: parent
                                    visible: plCardCoverImg.resolvedThumb === ""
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
                                visible: (plDelegate.modelData.seasonCount || 0) > 1
                                name: "layers"
                                size: 13
                                color: Theme.primary
                            }
                            StyledText {
                                visible: (plDelegate.modelData.seasonCount || 0) > 1
                                text: (plDelegate.modelData.seasonCount || 0) + "S"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: Font.Bold
                                color: Theme.primary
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
                readonly property bool isActiveView: root.currentSection === "folders" && root.selectedFolderName === ""
                opacity: isActiveView ? 1.0 : 0.0
                visible: opacity > 0.01
                transform: Translate { y: parent.isActiveView ? 0 : 14; Behavior on y { DAnim { duration: 220; easing.type: Easing.OutCubic } } }
                Behavior on opacity { DAnim { duration: 200; easing.type: Easing.OutCubic } }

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

            // Sub-view: OTT Style Playlist Detail View
            Item {
                id: ottPlaylistContainer
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                anchors.topMargin: 76
                anchors.bottomMargin: Theme.spacingL
                readonly property bool isActiveView: SettingsData.ottPlaylistUi && root.currentSection === "playlists" && root.selectedPlaylistObj !== null
                opacity: isActiveView ? 1.0 : 0.0
                visible: opacity > 0.01
                transform: Translate { y: ottPlaylistContainer.isActiveView ? 0 : 18; Behavior on y { DAnim { duration: 240; easing.type: Easing.OutCubic } } }
                Behavior on opacity { DAnim { duration: 220; easing.type: Easing.OutCubic } }

                readonly property var plItems: root.filteredVideos || []
                readonly property var plMeta: (SettingsData.playlistMetadata && SettingsData.playlistMetadata[plName]) ? SettingsData.playlistMetadata[plName] : ({})
                function _asList(v) { return (v && typeof v === "object" && typeof v.length === "number") ? Array.prototype.slice.call(v) : []; }
                readonly property var plSeasons: (plMeta && plMeta.includeSeasons !== false) ? _asList(plMeta.seasons) : []
                readonly property var plCast: (plMeta && plMeta.includeCast !== false) ? _asList(plMeta.cast) : []
                readonly property var plCrew: (plMeta && plMeta.includeCrew !== false) ? _asList(plMeta.crew) : []
                readonly property var plCharacters: (plMeta && plMeta.includeCharacters !== false) ? _asList(plMeta.characters) : []
                readonly property var plMedia: (plMeta && plMeta.includeMedia !== false) ? _asList(plMeta.media) : []
                property string activeOttTab: "episodes"
                property real _tabContentOpacity: 1.0
                property real _tabContentOffset: 0.0
                onPlNameChanged: activeOttTab = "episodes"
                onActiveOttTabChanged: {
                    ottTabSwitchAnim.restart();
                }
                ParallelAnimation {
                    id: ottTabSwitchAnim
                    NumberAnimation { target: ottPlaylistContainer; property: "_tabContentOpacity"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                    NumberAnimation { target: ottPlaylistContainer; property: "_tabContentOffset"; from: 28.0; to: 0.0; duration: 240; easing.type: Easing.OutCubic }
                }
                onVisibleChanged: {
                    if (visible && SettingsData.ottAutoMetadataPopup && (!SettingsData.playlistMetadata || !SettingsData.playlistMetadata[plName])) {
                        ottMetadataModal.openFor(plName);
                    }
                }
                readonly property string coverThumbPath: {
                    if (plItems.length === 0) return "";
                    const sorted = plItems.slice().sort((a, b) => {
                        const na = (a.name || a.title || a.path || "").toLowerCase();
                        const nb = (b.name || b.title || b.path || "").toLowerCase();
                        return na.localeCompare(nb, undefined, { numeric: true });
                    });
                    const first = sorted[0];
                    if (!first) return "";
                    const custom = (SettingsData.customVideoThumbnails && first.path && SettingsData.customVideoThumbnails[first.path]) ? SettingsData.customVideoThumbnails[first.path] : "";
                    return custom || first.thumbnail || first.thumbPath || "";
                }
                readonly property var epNumberMap: {
                    const sorted = plItems.slice().sort((a, b) => {
                        const na = (a.name || a.title || a.path || "").toLowerCase();
                        const nb = (b.name || b.title || b.path || "").toLowerCase();
                        return na.localeCompare(nb, undefined, { numeric: true });
                    });
                    const map = {};
                    for (let i = 0; i < sorted.length; i++) {
                        if (sorted[i].path) map[sorted[i].path] = i + 1;
                    }
                    return map;
                }
                readonly property string plName: root.selectedPlaylistObj ? (root.selectedPlaylistObj.name || "Playlist") : "Playlist"
                readonly property int resumeEpIndex: {
                    const last = VideoService.currentVideoPath || "";
                    if (last !== "") {
                        for (let i = 0; i < plItems.length; i++) {
                            if (plItems[i].path === last) return i;
                        }
                    }
                    return 0;
                }
                readonly property string watchStatusText: {
                    if (plItems.length === 0) return "EMPTY";
                    if (resumeEpIndex > 0) return "WATCHING EP " + (resumeEpIndex + 1);
                    return "WATCHING EP 1";
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: Theme.spacingL

                    // Left: Poster, Title, Watch CTA, Actions
                    Flickable {
                        Layout.preferredWidth: Math.min(480, Math.max(340, parent.width * 0.38))
                        Layout.fillHeight: true
                        contentHeight: ottLeftCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: ottLeftCol
                            width: parent.width
                            spacing: Theme.spacingM

                            // Poster Card
                            ClippingRectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Math.min(400, parent.width - Theme.spacingS)
                                Layout.preferredHeight: Layout.preferredWidth * 1.45
                                radius: Theme.cornerRadius * 1.5
                                color: Theme.surfaceContainerHigh
                                contentUnderBorder: true
                                border.width: 1
                                border.color: Theme.outlineVariant

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.Stretch
                                    asynchronous: true
                                    source: {
                                        if (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.coverUrl) {
                                            const u = ottPlaylistContainer.plMeta.coverUrl;
                                            return (u.startsWith("http") || u.startsWith("file://")) ? u : ("file://" + u);
                                        }
                                        return ottPlaylistContainer.coverThumbPath !== "" ? ("file://" + ottPlaylistContainer.coverThumbPath) : "";
                                    }
                                    visible: status === Image.Ready
                                }

                                DIcon {
                                    anchors.centerIn: parent
                                    name: "playlist_play"
                                    size: 56
                                    color: Theme.primary
                                    visible: parent.children[0].status !== Image.Ready
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.title) ? ottPlaylistContainer.plMeta.title : ottPlaylistContainer.plName
                                font.pixelSize: Theme.fontSizeLarge + 4
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                            }

                            // Series / Playlist Details
                            StyledText {
                                Layout.fillWidth: true
                                text: {
                                    const count = ottPlaylistContainer.plItems.length;
                                    let totalSec = 0;
                                    for (let i = 0; i < count; i++) {
                                        totalSec += (ottPlaylistContainer.plItems[i].duration || 0);
                                    }
                                    const hrs = Math.floor(totalSec / 3600);
                                    const mins = Math.floor((totalSec % 3600) / 60);
                                    const durStr = totalSec > 0 ? (hrs > 0 ? (hrs + "h " + mins + "m") : (mins + "m")) : "";
                                    return count + (count === 1 ? " Episode" : " Episodes") + (durStr !== "" ? ("  •  " + durStr) : "") + "  •  Playlist";
                                }
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.description)
                                    ? ottPlaylistContainer.plMeta.description
                                    : ((root.selectedPlaylistObj && root.selectedPlaylistObj.description) ? root.selectedPlaylistObj.description : "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.")
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceVariantText
                                opacity: 0.85
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                            }

                            // Metadata Badges Row (Subs, Audio, Watch Status)
                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 6

                                Rectangle {
                                    implicitWidth: subBadgeRow.implicitWidth + 16
                                    implicitHeight: 26
                                    radius: 6
                                    color: Theme.withAlpha(Theme.primary, 0.16)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.primary, 0.35)
                                    Row {
                                        id: subBadgeRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        DIcon { name: "subtitles"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: ottPlaylistContainer.plItems.length; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                }

                                Rectangle {
                                    implicitWidth: audBadgeRow.implicitWidth + 16
                                    implicitHeight: 26
                                    radius: 6
                                    color: Theme.withAlpha(Theme.primary, 0.16)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.primary, 0.35)
                                    Row {
                                        id: audBadgeRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        DIcon { name: "mic"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: ottPlaylistContainer.plItems.length; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                }

                                Rectangle {
                                    implicitWidth: statusTxt.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 6
                                    color: Theme.withAlpha(Theme.primary, 0.16)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.primary, 0.35)
                                    StyledText {
                                        id: statusTxt
                                        anchors.centerIn: parent
                                        text: ottPlaylistContainer.watchStatusText
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                        color: Theme.primary
                                    }
                                }
                            }

                            // Primary Watch / Continue CTA
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 42
                                radius: 21
                                color: ottWatchM.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                                opacity: ottPlaylistContainer.plItems.length > 0 ? 1.0 : 0.45

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 8
                                    DIcon { name: "play_arrow"; size: 20; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText {
                                        text: ottPlaylistContainer.resumeEpIndex > 0 ? ("Continue Ep " + (ottPlaylistContainer.resumeEpIndex + 1)) : "Watch Ep 1"
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: Font.DemiBold
                                        color: Theme.onPrimary || "#ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: ottWatchM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: ottPlaylistContainer.plItems.length > 0
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: VideoService.playCustomPlaylist(ottPlaylistContainer.plName, ottPlaylistContainer.resumeEpIndex)
                                }
                            }

                            // Secondary Action Pills (Grouped: Shuffle + Start from Ep 1 + Edit Metadata)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                readonly property real outerR: 17
                                readonly property real innerR: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    topLeftRadius: parent.outerR
                                    bottomLeftRadius: parent.outerR
                                    topRightRadius: ottShufM.containsMouse ? parent.outerR : parent.innerR
                                    bottomRightRadius: ottShufM.containsMouse ? parent.outerR : parent.innerR
                                    Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    color: ottShufM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                    border.width: 1
                                    border.color: Theme.outlineVariant
                                    Row {
                                        anchors.centerIn: parent; spacing: 6
                                        DIcon { name: "shuffle"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: "Shuffle"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea {
                                        id: ottShufM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            VideoService.playlistShuffled = true;
                                            VideoService.playCustomPlaylist(ottPlaylistContainer.plName, 0);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    visible: ottPlaylistContainer.resumeEpIndex > 0
                                    implicitHeight: 34
                                    radius: ottRestartM.containsMouse ? parent.outerR : parent.innerR
                                    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    color: ottRestartM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                    border.width: 1
                                    border.color: Theme.outlineVariant
                                    Row {
                                        anchors.centerIn: parent; spacing: 6
                                        DIcon { name: "replay"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: "Start from Ep 1"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea {
                                        id: ottRestartM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: VideoService.playCustomPlaylist(ottPlaylistContainer.plName, 0)
                                    }
                                }

                                Rectangle {
                                    id: ottBookmarksBtn
                                    readonly property int bmCount: VideoService.getBookmarksForPlaylist(ottPlaylistContainer.plName).length
                                    visible: bmCount > 0
                                    implicitWidth: ottBmRow.implicitWidth + 18
                                    implicitHeight: 34
                                    radius: ottBmM.containsMouse ? parent.outerR : parent.innerR
                                    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    color: ottBmM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                    border.width: 1
                                    border.color: ottBmM.containsMouse ? Theme.primary : Theme.outlineVariant
                                    Row {
                                        id: ottBmRow; anchors.centerIn: parent; spacing: 5
                                        DIcon { name: "bookmark"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: ottBookmarksBtn.bmCount; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea {
                                        id: ottBmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: playlistBookmarksPopup.openFor(ottPlaylistContainer.plName)
                                    }
                                    DTooltipHost { target: ottBookmarksBtn; hoverArea: ottBmM; text: "Play Bookmarked Sections"; side: "bottom" }
                                }

                                Rectangle {
                                    implicitWidth: 40
                                    implicitHeight: 34
                                    topLeftRadius: (ottEditMetaM.containsMouse || ottMetadataModal.opened) ? parent.outerR : parent.innerR
                                    bottomLeftRadius: (ottEditMetaM.containsMouse || ottMetadataModal.opened) ? parent.outerR : parent.innerR
                                    topRightRadius: parent.outerR
                                    bottomRightRadius: parent.outerR
                                    Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    color: (ottEditMetaM.containsMouse || ottMetadataModal.opened) ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                    border.width: 1
                                    border.color: Theme.outlineVariant
                                    DIcon { anchors.centerIn: parent; name: "edit"; size: 16; color: Theme.primary }
                                    MouseArea {
                                        id: ottEditMetaM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: ottMetadataModal.openFor(ottPlaylistContainer.plName)
                                    }
                                    DTooltipHost { target: parent; hoverArea: ottEditMetaM; text: "Edit Metadata"; side: "bottom" }
                                }
                            }

                            // Series / Playlist Details Table
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: Theme.outlineVariant
                                opacity: 0.5
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: Theme.spacingM
                                rowSpacing: 6

                                StyledText { text: "Start Date:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.startDate) }
                                StyledText { text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.startDate) ? ottPlaylistContainer.plMeta.startDate : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.startDate) }

                                StyledText { text: "Country:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.country) }
                                StyledText { text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.country) ? ottPlaylistContainer.plMeta.country : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.country) }

                                StyledText { text: "Genres:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.genres) }
                                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.genres) ? ottPlaylistContainer.plMeta.genres : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.genres) }

                                StyledText { text: "Premiered:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.premiered) }
                                StyledText { text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.premiered) ? ottPlaylistContainer.plMeta.premiered : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.premiered) }

                                StyledText { text: "Episodes:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                StyledText { text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.episodes) ? ottPlaylistContainer.plMeta.episodes : ottPlaylistContainer.plItems.length; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText }

                                StyledText { text: "Duration:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                StyledText {
                                    font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText
                                    text: {
                                        if (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.duration) return ottPlaylistContainer.plMeta.duration;
                                        let totalSec = 0;
                                        for (let i = 0; i < ottPlaylistContainer.plItems.length; i++) totalSec += (ottPlaylistContainer.plItems[i].duration || 0);
                                        if (totalSec <= 0) return "—";
                                        const hrs = Math.floor(totalSec / 3600);
                                        const mins = Math.floor((totalSec % 3600) / 60);
                                        return hrs > 0 ? (hrs + "h " + mins + "m") : (mins + "m");
                                    }
                                }

                                StyledText { text: "Score:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.score) }
                                StyledText { text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.score) ? ottPlaylistContainer.plMeta.score : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.score) }

                                StyledText { text: "Studios:"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.studios) }
                                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.studios) ? ottPlaylistContainer.plMeta.studios : ""; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; visible: !!(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.studios) }
                            }
                        }
                    }

                    // Right: Settings-style Container with Episodes Grid
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.cornerRadius * 1.5
                        color: Theme.surfaceContainerLow
                        border.width: 1
                        border.color: Theme.outlineVariant
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.spacingM
                            spacing: Theme.spacingM

                            // Top Tab Pills (Episodes, Seasons, Cast, Crew, Characters, Media)
                            Flickable {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                contentWidth: ottTabsRow.implicitWidth
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Row {
                                    id: ottTabsRow
                                    spacing: 4
                                    readonly property real outerR: 17
                                    readonly property real innerR: 6

                                    Repeater {
                                        id: ottTabRepeater
                                        model: {
                                            const t = [{ id: "episodes", label: "Episodes", icon: "playlist_play", count: ottPlaylistContainer.plItems.length }];
                                            if (ottPlaylistContainer.plSeasons.length > 0) t.push({ id: "seasons", label: "Seasons", icon: "video_library", count: ottPlaylistContainer.plSeasons.length });
                                            if (ottPlaylistContainer.plCast.length > 0) t.push({ id: "cast", label: "Cast", icon: "group", count: ottPlaylistContainer.plCast.length });
                                            if (ottPlaylistContainer.plCrew.length > 0) t.push({ id: "crew", label: "Crew", icon: "movie_creation", count: ottPlaylistContainer.plCrew.length });
                                            if (ottPlaylistContainer.plCharacters.length > 0) t.push({ id: "characters", label: "Characters", icon: "face", count: ottPlaylistContainer.plCharacters.length });
                                            if (ottPlaylistContainer.plMedia.length > 0) t.push({ id: "media", label: "Media", icon: "perm_media", count: ottPlaylistContainer.plMedia.length });
                                            return t;
                                        }

                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            readonly property bool isActive: ottPlaylistContainer.activeOttTab === modelData.id
                                            readonly property bool isFirst: index === 0
                                            readonly property bool isLast: index === ottTabRepeater.count - 1
                                            readonly property bool pillRound: isActive || tabHoverM.containsMouse
                                            implicitWidth: tabInnerRow.implicitWidth + 22
                                            implicitHeight: 34
                                            topLeftRadius: (isFirst || pillRound) ? ottTabsRow.outerR : ottTabsRow.innerR
                                            bottomLeftRadius: (isFirst || pillRound) ? ottTabsRow.outerR : ottTabsRow.innerR
                                            topRightRadius: (isLast || pillRound) ? ottTabsRow.outerR : ottTabsRow.innerR
                                            bottomRightRadius: (isLast || pillRound) ? ottTabsRow.outerR : ottTabsRow.innerR
                                            Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on color { ColorAnimation { duration: 180 } }
                                            color: isActive ? Theme.withAlpha(Theme.primary, 0.18) : (tabHoverM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                                            border.width: 1
                                            border.color: isActive ? Theme.primary : Theme.outlineVariant

                                            Row {
                                                id: tabInnerRow
                                                anchors.centerIn: parent
                                                spacing: 6
                                                DIcon { name: modelData.icon; size: 15; color: isActive ? Theme.primary : Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                                StyledText { text: modelData.label; font.pixelSize: Theme.fontSizeSmall; font.weight: isActive ? Font.DemiBold : Font.Normal; color: isActive ? Theme.primary : Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                                Rectangle {
                                                    implicitWidth: tabCntTxt.implicitWidth + 10
                                                    implicitHeight: 18
                                                    radius: 9
                                                    color: isActive ? Theme.primary : Theme.surfaceContainerHigh
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    StyledText { id: tabCntTxt; anchors.centerIn: parent; text: modelData.count; font.pixelSize: 10; font.weight: Font.Bold; color: isActive ? (Theme.onPrimary || "#ffffff") : Theme.surfaceVariantText }
                                                }
                                            }
                                            MouseArea {
                                                id: tabHoverM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ottPlaylistContainer.activeOttTab = modelData.id
                                            }
                                        }
                                    }
                                }
                            }

                            // Episodes Grid
                            GridView {
                                id: ottEpGrid
                                visible: ottPlaylistContainer.activeOttTab === "episodes"
                                opacity: ottPlaylistContainer._tabContentOpacity
                                transform: Translate { x: ottPlaylistContainer._tabContentOffset }
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                readonly property int targetThumbW: Math.max(160, playlistsListView.cardW)
                                readonly property int cols: Math.max(2, Math.floor(width / targetThumbW))
                                cellWidth: Math.floor(width / cols)
                                cellHeight: Math.round((cellWidth - 12) * 9 / 16) + 12
                                model: ottPlaylistContainer.plItems

                                delegate: Item {
                                    required property var modelData
                                    required property int index
                                    width: ottEpGrid.cellWidth
                                    height: ottEpGrid.cellHeight

                                    ClippingRectangle {
                                        id: epCard
                                        readonly property bool isSelected: Boolean(VideoService.selectedPaths && VideoService.selectedPaths.indexOf(modelData.path) !== -1)
                                        readonly property bool isMenuOpen: galleryContextMenu.visible && galleryContextMenu.targetPath === modelData.path
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        radius: Theme.cornerRadius
                                        color: isSelected
                                            ? Theme.withAlpha(Theme.primary, epM.containsMouse ? 0.42 : 0.34)
                                            : (isMenuOpen ? Theme.withAlpha(Theme.primary, 0.42) : Theme.surfaceContainerHigh)
                                        border.width: (isSelected || isMenuOpen || epM.containsMouse) ? 2 : 1
                                        border.color: (isSelected || isMenuOpen || epM.containsMouse) ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.25)

                                        ClippingRectangle {
                                            anchors.fill: parent
                                            anchors.margins: (epCard.isSelected || epCard.isMenuOpen) ? 8 : 0
                                            radius: (epCard.isSelected || epCard.isMenuOpen) ? (Style.cornerRadiusM ?? 10) : Theme.cornerRadius
                                            color: "transparent"
                                            Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                                            Image {
                                                anchors.fill: parent
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                source: {
                                                    const custom = (SettingsData.customVideoThumbnails && modelData.path && SettingsData.customVideoThumbnails[modelData.path]) ? SettingsData.customVideoThumbnails[modelData.path] : "";
                                                    const t = custom || modelData.thumbnail || modelData.thumbPath || "";
                                                    return t !== "" ? ("file://" + t) : "";
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.bottom: parent.bottom
                                            anchors.margins: (epCard.isSelected || epCard.isMenuOpen) ? 12 : 6
                                            z: 1
                                            implicitWidth: epLbl.implicitWidth + 10
                                            implicitHeight: 20
                                            radius: 6
                                            color: Qt.rgba(0, 0, 0, 0.72)
                                            Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                            StyledText {
                                                id: epLbl
                                                anchors.centerIn: parent
                                                text: "Ep " + (ottPlaylistContainer.epNumberMap[modelData.path] || (index + 1))
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                color: "#ffffff"
                                            }
                                        }

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: (epCard.isSelected || epCard.isMenuOpen) ? 12 : 6
                                            z: 2
                                            visible: VideoService.selectionMode || epM.containsMouse
                                            width: 24; height: 24; radius: 12
                                            color: epCard.isSelected ? Theme.primary : Qt.rgba(0, 0, 0, 0.55)
                                            border.width: 1.5; border.color: "#ffffff"
                                            Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                            DIcon { anchors.centerIn: parent; name: "check"; size: 14; color: Theme.onPrimary || "#ffffff"; visible: epCard.isSelected }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: VideoService.toggleSelect(modelData.path)
                                            }
                                        }

                                        MouseArea {
                                            id: epM
                                            anchors.fill: parent
                                            z: 0
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                if (mouse.button === Qt.RightButton) {
                                                    const pt = epM.mapToItem(null, mouse.x, mouse.y);
                                                    galleryContextMenu.openAt(modelData.path, modelData.name || modelData.title || "", pt.x, pt.y);
                                                } else if (VideoService.selectionMode || (mouse.modifiers & Qt.ControlModifier)) {
                                                    VideoService.toggleSelect(modelData.path);
                                                } else {
                                                    VideoService.playCustomPlaylist(ottPlaylistContainer.plName, modelData.path || index);
                                                }
                                            }
                                        }

                                        DTooltipHost {
                                            target: epCard
                                            hoverArea: epM
                                            text: modelData.name || modelData.title || ""
                                            side: "bottom"
                                        }
                                    }
                                }
                            }

                            // Extra Tabs Grid (Seasons, Cast, Crew, Characters, Media)
                            GridView {
                                id: ottExtraGrid
                                visible: ottPlaylistContainer.activeOttTab !== "episodes"
                                opacity: ottPlaylistContainer._tabContentOpacity
                                transform: Translate { x: ottPlaylistContainer._tabContentOffset }
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                readonly property bool isMediaTab: ottPlaylistContainer.activeOttTab === "media" || ottPlaylistContainer.activeOttTab === "seasons"
                                readonly property int targetExtraW: ottPlaylistContainer.activeOttTab === "seasons" ? Math.max(160, playlistsListView.cardW) : (isMediaTab ? 260 : 155)
                                readonly property int cols: Math.max(isMediaTab ? 2 : 3, Math.floor(width / targetExtraW))
                                cellWidth: Math.floor(width / cols)
                                cellHeight: isMediaTab ? Math.round((cellWidth - 12) * 9 / 16) + 46 : Math.round((cellWidth - 12) * 1.32) + 46
                                model: {
                                    switch (ottPlaylistContainer.activeOttTab) {
                                        case "seasons": return ottPlaylistContainer.plSeasons;
                                        case "cast": return ottPlaylistContainer.plCast;
                                        case "crew": return ottPlaylistContainer.plCrew;
                                        case "characters": return ottPlaylistContainer.plCharacters;
                                        case "media": return ottPlaylistContainer.plMedia;
                                        default: return [];
                                    }
                                }

                                delegate: Item {
                                    required property var modelData
                                    width: ottExtraGrid.cellWidth
                                    height: ottExtraGrid.cellHeight

                                    ColumnLayout {
                                        id: extraCardCol
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 4
                                        readonly property bool isCurrentSeason: {
                                            if (ottPlaylistContainer.activeOttTab !== "seasons") return false;
                                            if (ottExtraGrid.count === 1) return true;
                                            const curPl = ottPlaylistContainer.plName;
                                            const list = ottExtraGrid.model;
                                            // 1. If any season is explicitly linked to the current playlist, only that season is Current
                                            if (list && typeof list.length === "number") {
                                                for (let i = 0; i < list.length; i++) {
                                                    if (list[i] && list[i].linkedPlaylist && list[i].linkedPlaylist === curPl) {
                                                        return modelData.linkedPlaylist === curPl;
                                                    }
                                                }
                                            }
                                            // 2. Otherwise, if selectedSeason is set, match strictly by season number
                                            const selNum = (ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.selectedSeason) ? ottPlaylistContainer.plMeta.selectedSeason : 0;
                                            if (selNum > 0) {
                                                return modelData.number === selNum;
                                            }
                                            // 3. Final fallback: exact name match only (never substring, so anime S1 never matches S2+)
                                            const sName = (modelData.name || "").trim().toLowerCase();
                                            return sName !== "" && curPl.trim().toLowerCase() === sName;
                                        }

                                        readonly property string mediaUrl: (modelData.image || modelData.coverUrl || modelData.url || "").toString()
                                        readonly property bool isMediaPoster: ottPlaylistContainer.activeOttTab === "media" && mediaUrl !== "" && Boolean(ottPlaylistContainer.plMeta && ottPlaylistContainer.plMeta.coverUrl && ottPlaylistContainer.plMeta.coverUrl === mediaUrl)
                                        readonly property bool isMediaCover: ottPlaylistContainer.activeOttTab === "media" && mediaUrl !== "" && Boolean(SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[ottPlaylistContainer.plName] === mediaUrl)
                                        readonly property bool isMediaMenuOpen: ottPlaylistContainer.activeOttTab === "media" && mediaContextMenu.visible && mediaContextMenu.targetUrl === mediaUrl
                                        readonly property bool isMediaSelected: isMediaPoster || isMediaCover || isMediaMenuOpen

                                        ClippingRectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: Theme.cornerRadius
                                            color: extraCardCol.isMediaSelected
                                                ? Theme.withAlpha(Theme.primary, extraMouse.containsMouse ? 0.42 : 0.34)
                                                : Theme.surfaceContainerHigh
                                            border.width: (parent.isCurrentSeason || parent.isMediaSelected || (ottPlaylistContainer.activeOttTab === "media" && extraMouse.containsMouse)) ? 2.5 : 1
                                            border.color: (parent.isCurrentSeason || parent.isMediaSelected || (ottPlaylistContainer.activeOttTab === "media" && extraMouse.containsMouse)) ? Theme.primary : Theme.outlineVariant

                                            ClippingRectangle {
                                                anchors.fill: parent
                                                anchors.margins: extraCardCol.isMediaSelected ? 8 : 0
                                                radius: extraCardCol.isMediaSelected ? (Style.cornerRadiusM ?? 10) : Theme.cornerRadius
                                                color: "transparent"
                                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                                                Image {
                                                    id: extraBlurBg
                                                    anchors.fill: parent
                                                    visible: false
                                                    source: ottPlaylistContainer.activeOttTab === "media" ? extraImg.source : ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                }
                                                MultiEffect {
                                                    anchors.fill: parent
                                                    visible: ottPlaylistContainer.activeOttTab === "media" && extraImg.status === Image.Ready
                                                    source: extraBlurBg
                                                    blurEnabled: true
                                                    blur: 1.0
                                                    blurMax: 48
                                                    brightness: -0.15
                                                    saturation: 1.15
                                                }
                                                Image {
                                                    id: extraImg
                                                    anchors.fill: parent
                                                    fillMode: ottPlaylistContainer.activeOttTab === "media" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    source: {
                                                        if (ottPlaylistContainer.activeOttTab === "seasons") {
                                                            const targetPl = modelData.linkedPlaylist || (extraCardCol.isCurrentSeason ? ottPlaylistContainer.plName : "");
                                                            if (targetPl) {
                                                                const res = root.resolvePlaylistCover(targetPl, modelData.image || modelData.coverUrl || "");
                                                                if (res) return (res.startsWith("http://") || res.startsWith("https://") || res.startsWith("file://")) ? res : ("file://" + res);
                                                            }
                                                        }
                                                        const u = modelData.image || modelData.coverUrl || "";
                                                        return u !== "" ? u : "";
                                                    }
                                                }
                                                DIcon {
                                                    anchors.centerIn: parent
                                                    name: ottExtraGrid.isMediaTab ? "image" : "person"
                                                    size: 32
                                                    color: Theme.surfaceVariantText
                                                    visible: extraImg.status !== Image.Ready
                                                }
                                            }
                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: extraCardCol.isMediaSelected ? 12 : 6
                                                visible: extraCardCol.isMediaPoster || extraCardCol.isMediaCover
                                                implicitWidth: mediaBadgeLbl.implicitWidth + 10
                                                implicitHeight: 20
                                                radius: 10
                                                z: 2
                                                color: Theme.withAlpha(Theme.primary, 0.88)
                                                Behavior on anchors.margins { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                                                StyledText {
                                                    id: mediaBadgeLbl
                                                    anchors.centerIn: parent
                                                    text: (extraCardCol.isMediaPoster && extraCardCol.isMediaCover) ? "Poster & Cover" : (extraCardCol.isMediaPoster ? "Poster" : "Cover")
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    color: Theme.onPrimary || "#ffffff"
                                                }
                                            }
                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 6
                                                visible: extraCardCol.isCurrentSeason
                                                implicitWidth: curSeasonLbl.implicitWidth + 10
                                                implicitHeight: 20
                                                radius: 10
                                                color: Theme.withAlpha(Theme.primary, 0.78)
                                                StyledText {
                                                    id: curSeasonLbl
                                                    anchors.centerIn: parent
                                                    text: "Current"
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    color: Theme.onPrimary || "#ffffff"
                                                }
                                            }
                                            MouseArea {
                                                id: extraMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                enabled: (ottPlaylistContainer.activeOttTab === "seasons" && ottExtraGrid.count > 1 && !extraCardCol.isCurrentSeason) || ottPlaylistContainer.activeOttTab === "media"
                                                cursorShape: (ottPlaylistContainer.activeOttTab === "seasons" && ottExtraGrid.count > 1 && !extraCardCol.isCurrentSeason) ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: mouse => {
                                                    if (mouse.button === Qt.RightButton) {
                                                        if (ottPlaylistContainer.activeOttTab === "media") {
                                                            const imgUrl = (modelData.image || modelData.coverUrl || modelData.url || "").toString();
                                                            if (imgUrl) {
                                                                const gp = mapToItem(Overlay.overlay, mouse.x, mouse.y);
                                                                mediaContextMenu.openFor(imgUrl, gp.x, gp.y);
                                                            }
                                                        }
                                                        return;
                                                    }
                                                    if (ottPlaylistContainer.activeOttTab === "seasons" && ottExtraGrid.count > 1 && !extraCardCol.isCurrentSeason) {
                                                        if (modelData.linkedPlaylist && VideoService.customPlaylists && VideoService.customPlaylists[modelData.linkedPlaylist]) {
                                                            root.selectedPlaylistObj = { name: modelData.linkedPlaylist, items: VideoService.customPlaylists[modelData.linkedPlaylist] };
                                                        } else {
                                                            linkSeasonPopup.openFor(modelData);
                                                        }
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.left: parent.left
                                                anchors.margins: 6
                                                z: 2
                                                visible: ottPlaylistContainer.activeOttTab === "seasons" && !!modelData.linkedPlaylist
                                                width: 24; height: 24; radius: 12
                                                color: unlinkM.containsMouse ? Theme.errorContainer : Theme.withAlpha(Theme.surfaceContainerHigh, 0.88)
                                                border.width: 1
                                                border.color: unlinkM.containsMouse ? Theme.error : Theme.withAlpha(Theme.outlineVariant, 0.45)
                                                DIcon { anchors.centerIn: parent; name: "link_off"; size: 13; color: unlinkM.containsMouse ? Theme.error : Theme.surfaceText }
                                                MouseArea {
                                                    id: unlinkM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        const curPl = ottPlaylistContainer.plName;
                                                        const next = Object.assign({}, SettingsData.playlistMetadata || {});
                                                        if (next[curPl] && next[curPl].seasons && typeof next[curPl].seasons.length === "number") {
                                                            const updatedSeasons = Array.prototype.slice.call(next[curPl].seasons);
                                                            let unlinkedName = "";
                                                            for (let i = 0; i < updatedSeasons.length; i++) {
                                                                if (updatedSeasons[i].number === modelData.number) {
                                                                    unlinkedName = updatedSeasons[i].linkedPlaylist || "";
                                                                    const copy = Object.assign({}, updatedSeasons[i]);
                                                                    delete copy.linkedPlaylist;
                                                                    updatedSeasons[i] = copy;
                                                                }
                                                            }
                                                            if (unlinkedName) {
                                                                for (let i = 0; i < updatedSeasons.length; i++) {
                                                                    if (updatedSeasons[i].linkedPlaylist === unlinkedName) {
                                                                        const copy = Object.assign({}, updatedSeasons[i]);
                                                                        delete copy.linkedPlaylist;
                                                                        updatedSeasons[i] = copy;
                                                                    }
                                                                }
                                                            }
                                                            next[curPl] = Object.assign({}, next[curPl], { seasons: updatedSeasons });
                                                            if (unlinkedName && next[unlinkedName] && next[unlinkedName].seasons) {
                                                                const stripped = Array.prototype.slice.call(next[unlinkedName].seasons).map(s => {
                                                                    const c = Object.assign({}, s);
                                                                    delete c.linkedPlaylist;
                                                                    return c;
                                                                });
                                                                next[unlinkedName] = Object.assign({}, next[unlinkedName], { seasons: stripped });
                                                            }
                                                            for (let i = 0; i < updatedSeasons.length; i++) {
                                                                const lp = updatedSeasons[i].linkedPlaylist;
                                                                if (lp && next[lp] && next[lp].seasons) {
                                                                    next[lp] = Object.assign({}, next[lp], { seasons: updatedSeasons });
                                                                }
                                                            }
                                                            SettingsData.playlistMetadata = next;
                                                        }
                                                    }
                                                }
                                                DTooltipHost { target: parent; hoverArea: unlinkM; text: "Unlink playlist"; side: "bottom" }
                                            }
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: modelData.name || modelData.title || ""
                                            font.pixelSize: Theme.fontSizeSmall - 1
                                            font.weight: Font.Medium
                                            color: Theme.surfaceText
                                            elide: Text.ElideRight
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            visible: !!(modelData.role || modelData.type || modelData.premiered)
                                            text: modelData.role || modelData.type || modelData.premiered || ""
                                            font.pixelSize: 10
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
                readonly property bool isActiveView: (root.currentSection === "all" || root.selectedFolderName !== "" || root.selectedPlaylistObj !== null) && !ottPlaylistContainer.isActiveView
                opacity: isActiveView ? 1.0 : 0.0
                visible: opacity > 0.01
                transform: Translate { y: videoGridContainer.isActiveView ? 0 : 18; Behavior on y { DAnim { duration: 240; easing.type: Easing.OutCubic } } }
                Behavior on opacity { DAnim { duration: 220; easing.type: Easing.OutCubic } }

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
                    property real pillGap: 4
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
                        readonly property bool isSearchActive: searchBoxInput.activeFocus || vSearchHover.hovered || (isCollapsed && vCollapsedMouse.containsMouse)
                        topLeftRadius: 24
                        bottomLeftRadius: 24
                        topRightRadius: isSearchActive ? 24 : 6
                        bottomRightRadius: isSearchActive ? 24 : 6
                        Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        color: isSearchActive
                            ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)
                            : Theme.withAlpha(Theme.surfaceContainerHigh, 0.48)
                        border.color: isSearchActive ? Theme.primary : M3E.stroke(Theme.outlineVariant, M3E.strokeSurface)
                        border.width: searchBoxInput.activeFocus ? 2 : 1
                        clip: true

                        HoverHandler {
                            id: vSearchHover
                            enabled: !searchPill.isCollapsed
                            cursorShape: Qt.IBeamCursor
                        }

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
                            cornerRadius: filterPill.radius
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

        // Floating Play Bookmarks pill (standard playlist view, right next to backPill)
        Rectangle {
            id: plBookmarksPill
            readonly property string curPlName: root.selectedPlaylistObj ? (root.selectedPlaylistObj.name || "") : ""
            readonly property int bmCount: curPlName ? VideoService.getBookmarksForPlaylist(curPlName).length : 0
            readonly property bool showPill: root.selectedPlaylistObj !== null && !ottPlaylistContainer.isActiveView && bmCount > 0
            anchors.top: parent.top
            anchors.topMargin: 16
            anchors.left: backPill.right
            anchors.leftMargin: 8
            implicitWidth: plBmPillRow.implicitWidth + 24
            height: 48
            z: 30
            radius: (plBmPillM.containsMouse || plBmPillM.pressed) ? 24 : 16
            opacity: showPill ? 1.0 : 0.0
            visible: opacity > 0.01
            color: plBmPillM.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
            border.width: 1
            border.color: plBmPillM.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            Behavior on opacity { DAnim { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on radius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Row {
                id: plBmPillRow; anchors.centerIn: parent; spacing: 6
                DIcon { name: "bookmark"; size: 18; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Bookmarks (" + plBookmarksPill.bmCount + ")"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea {
                id: plBmPillM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: playlistBookmarksPopup.openFor(plBookmarksPill.curPlName)
            }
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
        property string searchQuery: ""
        readonly property var filteredPlaylists: {
            const all = Object.keys(VideoService.customPlaylists || {});
            const q = searchQuery.trim().toLowerCase();
            return q ? all.filter(k => k.toLowerCase().indexOf(q) !== -1) : all;
        }
        onClosed: {
            searchQuery = "";
            VideoService.clearSelection();
        }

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
            searchQuery = "";
            addPlSearchIn.text = "";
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
            width: addToPlaylistPopup.availableWidth
            spacing: 12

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

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: addPlSearchIn.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8
                    DIcon { name: "search"; size: 17; color: Theme.surfaceVariantText }
                    TextInput {
                        id: addPlSearchIn
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        onTextChanged: addToPlaylistPopup.searchQuery = text
                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search playlists..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                            visible: !addPlSearchIn.text && !addPlSearchIn.activeFocus
                        }
                    }
                    DIcon {
                        name: "close"
                        size: 16
                        color: Theme.surfaceVariantText
                        visible: addPlSearchIn.text.length > 0
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: addPlSearchIn.text = ""
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 280

                StyledText {
                    anchors.centerIn: parent
                    visible: addToPlaylistPopup.filteredPlaylists.length === 0
                    text: addToPlaylistPopup.searchQuery.trim() ? "No matching playlists" : "No playlists yet"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                ListView {
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    model: addToPlaylistPopup.filteredPlaylists
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        readonly property int totalCount: ListView.view.count
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === totalCount - 1
                        readonly property bool isInList: VideoService.areAllPathsInCustomPlaylist(modelData, addToPlaylistPopup.targetPaths)
                        readonly property bool isPill: isInList || plRowMouse.containsMouse
                        readonly property real pillR: height / 2
                        readonly property string thumb: addToPlaylistPopup.playlistThumb(modelData)

                        width: ListView.view.width
                        height: 56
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
                                    asynchronous: true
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
                                Item {
                                    id: addPlNameClip
                                    Layout.fillWidth: true
                                    implicitHeight: addPlNameTxt.implicitHeight
                                    clip: true
                                    readonly property real overflow: Math.max(0, addPlNameTxt.implicitWidth - width)
                                    readonly property bool shouldScroll: overflow > 2 && addToPlaylistPopup.visible
                                    StyledText {
                                        id: addPlNameTxt
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData
                                        font.pixelSize: Theme.fontSizeMedium - 1
                                        font.weight: Font.Medium
                                        color: isInList ? Theme.primary : Theme.surfaceText
                                        wrapMode: Text.NoWrap
                                        x: 0
                                        SequentialAnimation on x {
                                            running: addPlNameClip.shouldScroll
                                            loops: Animation.Infinite
                                            onRunningChanged: if (!running) addPlNameTxt.x = 0
                                            PauseAnimation { duration: 900 }
                                            NumberAnimation {
                                                to: -addPlNameClip.overflow
                                                duration: Math.max(1200, Math.round(addPlNameClip.overflow * 28))
                                                easing.type: Easing.InOutQuad
                                            }
                                            PauseAnimation { duration: 900 }
                                            NumberAnimation {
                                                to: 0
                                                duration: Math.max(800, Math.round(addPlNameClip.overflow * 18))
                                                easing.type: Easing.InOutQuad
                                            }
                                        }
                                    }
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
        property string searchQuery: ""
        readonly property var filteredPlaylists: {
            const q = searchQuery.trim().toLowerCase();
            return Object.keys(VideoService.customPlaylists || {}).filter(k =>
                k !== sourceName
                && sourceNames.indexOf(k) === -1
                && (!q || k.toLowerCase().indexOf(q) !== -1)
            );
        }
        readonly property int videoCount: (VideoService.customPlaylists[sourceName] || []).length
        function openFor(name) { sourceName = name; sourceNames = []; selectedTarget = ""; searchQuery = ""; mvPlSearchIn.text = ""; open(); }
        function openForList(names) { sourceName = ""; sourceNames = names || []; selectedTarget = ""; searchQuery = ""; mvPlSearchIn.text = ""; open(); }
        onClosed: searchQuery = ""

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
            width: movePlaylistPopup.availableWidth
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "drive_file_move"; size: 22; color: Theme.primary }
                StyledText { Layout.fillWidth: true; text: "Move to playlist"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            // Search bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: mvPlSearchIn.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8
                    DIcon { name: "search"; size: 17; color: Theme.surfaceVariantText }
                    TextInput {
                        id: mvPlSearchIn
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        onTextChanged: movePlaylistPopup.searchQuery = text
                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search playlists..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                            visible: !mvPlSearchIn.text && !mvPlSearchIn.activeFocus
                        }
                    }
                    DIcon {
                        name: "close"
                        size: 16
                        color: Theme.surfaceVariantText
                        visible: mvPlSearchIn.text.length > 0
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mvPlSearchIn.text = ""
                        }
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 280

                StyledText {
                    anchors.centerIn: parent
                    visible: movePlaylistPopup.filteredPlaylists.length === 0
                    text: movePlaylistPopup.searchQuery.trim() ? "No matching playlists" : "No destination playlists"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                ListView {
                    anchors.fill: parent
                    clip: true; spacing: 2
                    model: movePlaylistPopup.filteredPlaylists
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
                            Item {
                                id: mvPlNameClip
                                Layout.fillWidth: true
                                implicitHeight: mvPlNameTxt.implicitHeight
                                clip: true
                                readonly property real overflow: Math.max(0, mvPlNameTxt.implicitWidth - width)
                                readonly property bool shouldScroll: overflow > 2 && movePlaylistPopup.visible
                                StyledText {
                                    id: mvPlNameTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: isSel ? Theme.primary : Theme.surfaceText
                                    wrapMode: Text.NoWrap
                                    x: 0
                                    SequentialAnimation on x {
                                        running: mvPlNameClip.shouldScroll
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) mvPlNameTxt.x = 0
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: -mvPlNameClip.overflow
                                            duration: Math.max(1200, Math.round(mvPlNameClip.overflow * 28))
                                            easing.type: Easing.InOutQuad
                                        }
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: 0
                                            duration: Math.max(800, Math.round(mvPlNameClip.overflow * 18))
                                            easing.type: Easing.InOutQuad
                                        }
                                    }
                                }
                            }
                            StyledText { text: ((VideoService.customPlaylists[modelData] || []).length) + " videos"; font.pixelSize: 11; color: Theme.surfaceVariantText }
                        }
                        DIcon { name: isSel ? "check_circle" : "radio_button_unchecked"; size: 18; color: isSel ? Theme.primary : Theme.surfaceVariantText }
                    }
                    MouseArea { id: mvRowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: movePlaylistPopup.selectedTarget = modelData }
                }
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

    // OTT Series / Playlist Metadata Search & Edit Popup
    Popup {
        id: ottMetadataModal
        anchors.centerIn: Overlay.overlay
        width: Math.min(960, (Overlay.overlay ? Overlay.overlay.width : 1000) - 48)
        height: Math.min(820, (Overlay.overlay ? Overlay.overlay.height : 900) - 32)
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 140; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 140; easing.type: Easing.InCubic }
        }

        background: Rectangle {
            radius: Theme.cornerRadius * 1.5
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.outlineVariant
        }

        property string targetPlaylist: ""
        property bool searching: false
        property bool isAnimeSearch: true
        property string statusMsg: ""
        property var availableSeasons: []
        property var baseShowResult: ({})
        property var searchResults: []
        property int selectedResultIdx: 0
        property bool _syncingDropdowns: false
        property bool includeSeasons: true
        property bool includeCast: true
        property bool includeCrew: true
        property bool includeCharacters: true
        property bool includeMedia: true

        function openFor(plName) {
            targetPlaylist = plName;
            const existing = (SettingsData.playlistMetadata && SettingsData.playlistMetadata[plName]) ? SettingsData.playlistMetadata[plName] : ({});
            if (typeof existing.searchQuery === "string" && existing.searchQuery.trim() !== "") {
                metaSearchIn.text = existing.searchQuery;
            } else {
                metaSearchIn.text = (existing.title || plName)
                    .replace(/^\d{4}\s*[-–]\s*/g, "")
                    .replace(/\bSeason\s*\d+\b/gi, "")
                    .replace(/\bR\s*-\s*Rated\b/gi, "")
                    .replace(/[•|]/g, " ")
                    .replace(/\s+/g, " ")
                    .trim();
            }
            if (typeof existing.isAnimeSearch === "boolean") {
                isAnimeSearch = existing.isAnimeSearch;
            } else {
                isAnimeSearch = true;
            }
            metaTitleIn.text = existing.title || plName;
            metaDescIn.text = existing.description || "";
            metaCoverIn.text = existing.coverUrl || "";
            const existingPlCover = (SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[plName]) ? SettingsData.customPlaylistThumbnails[plName] : "";
            let existingHoriz = "";
            if (existingPlCover === "" && !existing.useFirstVideoThumb && existing.media && typeof existing.media.length === "number") {
                for (let mi = 0; mi < existing.media.length; mi++) {
                    const med = existing.media[mi];
                    if (!med || !med.image) continue;
                    const mt = (med.type || "").toLowerCase();
                    const mn = (med.name || "").toLowerCase();
                    if ((med.width && med.height && med.width > med.height) || /banner|backdrop|background|fanart|landscape|still|trailer|wallpaper/.test(mt) || /banner|backdrop|background|fanart|landscape/.test(mn)) {
                        existingHoriz = med.image;
                        break;
                    }
                }
            }
            metaPlCoverIn.text = existingPlCover !== "" ? existingPlCover : (existingHoriz !== "" ? existingHoriz : ((!existing.useFirstVideoThumb && existing.coverUrl) ? "Using poster image" : ""));
            metaGenresIn.text = existing.genres || "";
            metaCountryIn.text = existing.country || "";
            metaPremieredIn.text = existing.premiered || "";
            metaStartIn.text = existing.startDate || "";
            metaDurationIn.text = existing.duration || "";
            metaEpisodesIn.text = existing.episodes || "";
            metaScoreIn.text = existing.score || "";
            metaStudiosIn.text = existing.studios || "";
            statusMsg = "";
            searching = false;
            _syncingDropdowns = true;
            availableSeasons = ottPlaylistContainer._asList(existing.seasons);
            baseShowResult = existing;
            searchResults = [];
            selectedResultIdx = 0;
            includeSeasons = existing.includeSeasons !== false;
            includeCast = existing.includeCast !== false;
            includeCrew = existing.includeCrew !== false;
            includeCharacters = existing.includeCharacters !== false;
            includeMedia = existing.includeMedia !== false;
            open();
            _syncDropdownLabels();
            _syncingDropdowns = false;
        }

        function _currentResultLabel() {
            if (selectedResultIdx >= 0 && selectedResultIdx < searchResults.length) {
                const r = searchResults[selectedResultIdx];
                const tag = r.mediaType === "movie" ? " • Movie" : "";
                return (r.title || "Untitled") + (r.premiered ? (" (" + r.premiered + ")") : "") + tag;
            }
            return "";
        }

        function _currentSeasonLabel() {
            const sel = baseShowResult ? (baseShowResult.selectedSeason || 0) : 0;
            if (sel > 0) {
                const found = availableSeasons.find(s => s.number === sel);
                if (found) return found.name || ("Season " + found.number);
            }
            return "All / Series Overview";
        }

        function _syncDropdownLabels() {
            if (typeof resultDD !== "undefined" && resultDD)
                resultDD.currentValue = _currentResultLabel();
            if (typeof seasonDD !== "undefined" && seasonDD)
                seasonDD.currentValue = _currentSeasonLabel();
        }

        Process {
            id: metaSearchProc
            property string mode: "search" // "search" | "detail" | "season"
            stdout: StdioCollector {
                onStreamFinished: {
                    const m = metaSearchProc.mode;
                    metaSearchProc.running = false;
                    ottMetadataModal.searching = false;
                    const raw = text.trim();
                    if (raw === "") {
                        if (m === "search") ottMetadataModal.statusMsg = "No match found; you can enter details manually.";
                        return;
                    }
                    try {
                        const res = JSON.parse(raw);
                        if (res.error) {
                            if (m === "search") ottMetadataModal.statusMsg = "No match found; you can enter details manually.";
                            return;
                        }
                        ottMetadataModal._syncingDropdowns = true;
                        if (res.title) metaTitleIn.text = res.title;
                        if (res.description) metaDescIn.text = res.description;
                        if (res.coverUrl) metaCoverIn.text = res.coverUrl;
                        let foundHoriz = "";
                        if (res.media && typeof res.media.length === "number") {
                            for (let mi = 0; mi < res.media.length; mi++) {
                                const med = res.media[mi];
                                if (!med || !med.image) continue;
                                const mt = (med.type || "").toLowerCase();
                                const mn = (med.name || "").toLowerCase();
                                if ((med.width && med.height && med.width > med.height) || /banner|backdrop|background|fanart|landscape|still|trailer|wallpaper/.test(mt) || /banner|backdrop|background|fanart|landscape/.test(mn)) {
                                    foundHoriz = med.image;
                                    break;
                                }
                            }
                        }
                        if (foundHoriz !== "") metaPlCoverIn.text = foundHoriz;
                        else if (res.coverUrl) metaPlCoverIn.text = "Using poster image";
                        if (res.genres) metaGenresIn.text = res.genres;
                        if (res.country) metaCountryIn.text = res.country;
                        if (res.premiered) metaPremieredIn.text = res.premiered;
                        if (res.startDate) metaStartIn.text = res.startDate;
                        if (res.duration) metaDurationIn.text = res.duration;
                        if (res.episodes) metaEpisodesIn.text = res.episodes;
                        if (res.score) metaScoreIn.text = res.score;
                        if (res.studios) metaStudiosIn.text = res.studios;

                        if (m === "search") {
                            ottMetadataModal.baseShowResult = res;
                            ottMetadataModal.availableSeasons = Array.isArray(res.seasons) ? res.seasons : [];
                            if (Array.isArray(res.results)) {
                                ottMetadataModal.searchResults = res.results;
                                ottMetadataModal.selectedResultIdx = 0;
                            } else {
                                ottMetadataModal.searchResults = [];
                                ottMetadataModal.selectedResultIdx = 0;
                            }
                            const n = ottMetadataModal.searchResults.length;
                            ottMetadataModal.statusMsg = "Filled from " + (res.source || "Online") + (n > 1 ? (" (" + n + " results)") : "");
                        } else if (m === "detail") {
                            if (Array.isArray(res.seasons)) ottMetadataModal.availableSeasons = res.seasons;
                            ottMetadataModal.baseShowResult = Object.assign({}, ottMetadataModal.baseShowResult, res);
                            ottMetadataModal.statusMsg = "Loaded details & " + ottMetadataModal.availableSeasons.length + " season(s)";
                        } else if (m === "season") {
                            if (res.selectedSeason !== undefined) {
                                ottMetadataModal.baseShowResult = Object.assign({}, ottMetadataModal.baseShowResult, { selectedSeason: res.selectedSeason });
                            }
                            ottMetadataModal.statusMsg = "Loaded " + (res.source || ("Season " + (res.selectedSeason || "")));
                        }
                        ottMetadataModal._syncDropdownLabels();
                        ottMetadataModal._syncingDropdowns = false;
                    } catch (e) {
                        ottMetadataModal._syncingDropdowns = false;
                        if (m === "search") ottMetadataModal.statusMsg = "Failed to parse response; enter details manually.";
                    }
                }
            }
            onExited: (exitCode, exitStatus) => {
                if (ottMetadataModal.searching && !metaSearchProc.running) {
                    ottMetadataModal.searching = false;
                    if (exitCode !== 0 && ottMetadataModal.statusMsg.indexOf("Searching") === 0) {
                        ottMetadataModal.statusMsg = "Search error (exit " + exitCode + "); enter details manually.";
                    }
                }
            }
        }

        function searchOnline() {
            const rawQ = metaSearchIn.text.trim();
            if (!rawQ || ottMetadataModal.searching) return;
            metaSearchProc.running = false;
            metaSearchProc.mode = "search";
            searching = true;
            const isAnime = isAnimeSearch;
            const animePri = SettingsData.ottAnimeProviderPriority || "jikan";
            const nonAnimePri = SettingsData.ottNonAnimeProviderPriority || "tmdb";
            statusMsg = isAnime
                ? (animePri === "livechart" ? "Searching LiveChart.me → Jikan..." : "Searching Jikan → LiveChart.me...")
                : (nonAnimePri === "thetvdb" ? "Searching TheTVDB → TMDB..." : "Searching TMDB → TheTVDB...");

            const scriptPath = Qt.resolvedUrl("../../scripts/fetch_metadata.py").toString().replace(/^file:\/\//, "");
            metaSearchProc.command = [
                "python3", scriptPath,
                "--type", isAnime ? "anime" : "nonanime",
                "--priority", isAnime ? animePri : nonAnimePri,
                rawQ
            ];
            metaSearchProc.running = true;
        }

        function saveMeta() {
            const rawCover = metaCoverIn.text.trim();
            const applySave = function(finalCover) {
                const next = Object.assign({}, SettingsData.playlistMetadata || {});
                const prev = next[targetPlaylist] || {};
                const base = ottMetadataModal.baseShowResult || {};
                next[targetPlaylist] = {
                    title: metaTitleIn.text.trim() || targetPlaylist,
                    description: metaDescIn.text.trim(),
                    coverUrl: finalCover,
                    genres: metaGenresIn.text.trim(),
                    country: metaCountryIn.text.trim(),
                    premiered: metaPremieredIn.text.trim(),
                    startDate: metaStartIn.text.trim(),
                    duration: metaDurationIn.text.trim(),
                    episodes: metaEpisodesIn.text.trim(),
                    score: metaScoreIn.text.trim(),
                    studios: metaStudiosIn.text.trim(),
                    searchQuery: metaSearchIn.text.trim(),
                    isAnimeSearch: ottMetadataModal.isAnimeSearch,
                    selectedSeason: base.selectedSeason || prev.selectedSeason || 0,
                    includeSeasons: ottMetadataModal.includeSeasons,
                    includeCast: ottMetadataModal.includeCast,
                    includeCrew: ottMetadataModal.includeCrew,
                    includeCharacters: ottMetadataModal.includeCharacters,
                    includeMedia: ottMetadataModal.includeMedia,
                    coverPosY: (typeof prev.coverPosY === "number") ? prev.coverPosY : 0.5,
                    useFirstVideoThumb: metaPlCoverIn.text.trim() === "",
                    seasons: (ottMetadataModal.availableSeasons && ottMetadataModal.availableSeasons.length > 0) ? ottMetadataModal.availableSeasons : ottPlaylistContainer._asList(prev.seasons),
                    cast: ottPlaylistContainer._asList(base.cast).length > 0 ? ottPlaylistContainer._asList(base.cast) : ottPlaylistContainer._asList(prev.cast),
                    crew: ottPlaylistContainer._asList(base.crew).length > 0 ? ottPlaylistContainer._asList(base.crew) : ottPlaylistContainer._asList(prev.crew),
                    characters: ottPlaylistContainer._asList(base.characters).length > 0 ? ottPlaylistContainer._asList(base.characters) : ottPlaylistContainer._asList(prev.characters),
                    media: ottPlaylistContainer._asList(base.media).length > 0 ? ottPlaylistContainer._asList(base.media) : ottPlaylistContainer._asList(prev.media)
                };
                SettingsData.playlistMetadata = next;
                close();
            };
            const plCoverVal = metaPlCoverIn.text.trim();
            if (plCoverVal !== "" && plCoverVal !== "Using poster image") {
                VideoService.setCustomPlaylistThumbnail(targetPlaylist, plCoverVal);
            } else {
                VideoService.setCustomPlaylistThumbnail(targetPlaylist, "");
            }
            applySave(rawCover);
            if (rawCover !== "") {
                VideoService.cacheCustomImage(rawCover, function(cached) {
                    if (cached && cached !== rawCover) {
                        const updated = Object.assign({}, SettingsData.playlistMetadata || {});
                        if (updated[targetPlaylist]) {
                            updated[targetPlaylist] = Object.assign({}, updated[targetPlaylist], { coverUrl: cached });
                            SettingsData.playlistMetadata = updated;
                        }
                    }
                });
            }
        }

        contentItem: ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                Layout.fillWidth: true
                DIcon { name: "edit"; size: 20; color: Theme.surfaceText }
                StyledText { Layout.fillWidth: true; text: "Edit Metadata"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; color: Theme.surfaceText }
                Rectangle {
                    implicitWidth: resetMetaRow.implicitWidth + 20
                    implicitHeight: 32
                    radius: 16
                    color: resetMetaM.containsMouse ? Theme.surfaceContainerHighest : "transparent"
                    border.width: 1
                    border.color: Theme.outlineVariant
                    Row {
                        id: resetMetaRow; anchors.centerIn: parent; spacing: 6
                        DIcon { name: "restart_alt"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Reset"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: resetMetaM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const next = Object.assign({}, SettingsData.playlistMetadata || {});
                            delete next[ottMetadataModal.targetPlaylist];
                            SettingsData.playlistMetadata = next;
                            ottMetadataModal.openFor(ottMetadataModal.targetPlaylist);
                        }
                    }
                }
            }

            // 2-Panel Body: Left (Poster + Series Search) | Right (Metadata Fields)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spacingL

                // Left Panel
                ColumnLayout {
                    Layout.minimumWidth: 260
                    Layout.maximumWidth: 260
                    Layout.preferredWidth: 260
                    Layout.fillHeight: true
                    spacing: Theme.spacingS

                    // Playlist Cover / Thumbnail Card (16:9, above Poster)
                    ClippingRectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 135
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerLow
                        border.width: 1
                        border.color: Theme.outlineVariant

                        Image {
                            anchors.fill: parent
                            fillMode: Image.Stretch
                            asynchronous: true
                            source: {
                                const u = metaPlCoverIn.text.trim();
                                if (u === "Using poster image") {
                                    const p = metaCoverIn.text.trim();
                                    if (p !== "") return (p.startsWith("http") || p.startsWith("file://")) ? p : ("file://" + p);
                                } else if (u !== "") {
                                    return (u.startsWith("http") || u.startsWith("file://")) ? u : ("file://" + u);
                                }
                                return ottPlaylistContainer.coverThumbPath !== "" ? ("file://" + ottPlaylistContainer.coverThumbPath) : "";
                            }
                        }

                        Row {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.margins: 6
                            spacing: 4
                            readonly property real outerR: 15
                            readonly property real innerR: 6

                            Rectangle {
                                implicitWidth: plLinkBtnRow.implicitWidth + 14
                                implicitHeight: 26
                                topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                                topRightRadius: plLinkM.containsMouse ? parent.outerR : parent.innerR
                                bottomRightRadius: plLinkM.containsMouse ? parent.outerR : parent.innerR
                                Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: plLinkM.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)
                                border.width: 1; border.color: Theme.outlineVariant
                                Row {
                                    id: plLinkBtnRow; anchors.centerIn: parent; spacing: 4
                                    DIcon { name: "link"; size: 13; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Link"; font.pixelSize: 11; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: plLinkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: metaPlCoverIn.forceActiveFocus() }
                            }

                            Rectangle {
                                implicitWidth: plLocalBtnRow.implicitWidth + 14
                                implicitHeight: 26
                                topLeftRadius: plLocalM.containsMouse ? parent.outerR : parent.innerR
                                bottomLeftRadius: plLocalM.containsMouse ? parent.outerR : parent.innerR
                                topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                                Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: plLocalM.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)
                                border.width: 1; border.color: Theme.outlineVariant
                                Row {
                                    id: plLocalBtnRow; anchors.centerIn: parent; spacing: 4
                                    DIcon { name: "folder"; size: 13; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Local"; font.pixelSize: 11; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea {
                                    id: plLocalM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ottFileBrowser.targetField = "playlist";
                                        ottFileBrowser.open();
                                    }
                                }
                            }
                        }
                    }

                    // Cover Preview Card (Portrait, fills available height)
                    ClippingRectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerLow
                        border.width: 1
                        border.color: Theme.outlineVariant

                        Image {
                            id: ottModalPosterImg
                            anchors.fill: parent
                            fillMode: Image.Stretch
                            asynchronous: true
                            source: {
                                const u = metaCoverIn.text.trim();
                                if (u !== "") return (u.startsWith("http") || u.startsWith("file://")) ? u : ("file://" + u);
                                return ottPlaylistContainer.coverThumbPath !== "" ? ("file://" + ottPlaylistContainer.coverThumbPath) : "";
                            }
                        }

                        DLoadingIndicator {
                            anchors.centerIn: parent
                            implicitWidth: 32
                            implicitHeight: 32
                            visible: ottModalPosterImg.status === Image.Loading || ottMetadataModal.searching
                        }

                        Row {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.margins: 8
                            spacing: 4
                            readonly property real outerR: 15
                            readonly property real innerR: 6

                            Rectangle {
                                implicitWidth: ottLinkBtnRow.implicitWidth + 14
                                implicitHeight: 28
                                topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                                topRightRadius: ottLinkM.containsMouse ? parent.outerR : parent.innerR
                                bottomRightRadius: ottLinkM.containsMouse ? parent.outerR : parent.innerR
                                Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: ottLinkM.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)
                                border.width: 1; border.color: Theme.outlineVariant
                                Row {
                                    id: ottLinkBtnRow; anchors.centerIn: parent; spacing: 4
                                    DIcon { name: "link"; size: 13; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Link"; font.pixelSize: 11; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: ottLinkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: metaCoverIn.forceActiveFocus() }
                            }

                            Rectangle {
                                implicitWidth: ottLocalBtnRow.implicitWidth + 14
                                implicitHeight: 28
                                topLeftRadius: ottLocalM.containsMouse ? parent.outerR : parent.innerR
                                bottomLeftRadius: ottLocalM.containsMouse ? parent.outerR : parent.innerR
                                topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                                Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: ottLocalM.containsMouse ? Theme.surfaceContainerHighest : Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)
                                border.width: 1; border.color: Theme.outlineVariant
                                Row {
                                    id: ottLocalBtnRow; anchors.centerIn: parent; spacing: 4
                                    DIcon { name: "folder"; size: 13; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: "Local"; font.pixelSize: 11; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea {
                                    id: ottLocalM
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ottFileBrowser.targetField = "poster";
                                        ottFileBrowser.open();
                                    }
                                }
                            }
                        }
                    }

                    // Search Metadata Header (matching Settings section headers)
                    Row {
                        Layout.fillWidth: true
                        spacing: Theme.spacingS
                        DIcon { name: "search"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Search Metadata"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    }

                    // Anime / Non-Anime Selector
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property real outerR: 15
                        readonly property real innerR: 6

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                            topRightRadius: (ottMetadataModal.isAnimeSearch || aniBtnM.containsMouse) ? parent.outerR : parent.innerR
                            bottomRightRadius: (ottMetadataModal.isAnimeSearch || aniBtnM.containsMouse) ? parent.outerR : parent.innerR
                            Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }
                            Behavior on border.color { DColorAnim { duration: Style.shortDuration } }
                            color: ottMetadataModal.isAnimeSearch ? Theme.primary : (aniBtnM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow)
                            border.width: 1; border.color: (ottMetadataModal.isAnimeSearch || aniBtnM.containsMouse) ? Theme.primary : Theme.outlineVariant
                            StyledText {
                                anchors.centerIn: parent; text: "Anime"
                                font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium
                                color: ottMetadataModal.isAnimeSearch ? (Theme.onPrimary || "#ffffff") : Theme.surfaceText
                            }
                            MouseArea { id: aniBtnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ottMetadataModal.isAnimeSearch = true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            topLeftRadius: (!ottMetadataModal.isAnimeSearch || nonAniBtnM.containsMouse) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (!ottMetadataModal.isAnimeSearch || nonAniBtnM.containsMouse) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                            Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }
                            Behavior on border.color { DColorAnim { duration: Style.shortDuration } }
                            color: !ottMetadataModal.isAnimeSearch ? Theme.primary : (nonAniBtnM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow)
                            border.width: 1; border.color: (!ottMetadataModal.isAnimeSearch || nonAniBtnM.containsMouse) ? Theme.primary : Theme.outlineVariant
                            StyledText {
                                anchors.centerIn: parent; text: "Non-Anime"
                                font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium
                                color: !ottMetadataModal.isAnimeSearch ? (Theme.onPrimary || "#ffffff") : Theme.surfaceText
                            }
                            MouseArea { id: nonAniBtnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ottMetadataModal.isAnimeSearch = false }
                        }
                    }

                    // Grouped First-Last Search Field + Search Button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property real outerR: 18
                        readonly property real innerR: 6

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                            topRightRadius: parent.innerR; bottomRightRadius: parent.innerR
                            color: Theme.surfaceContainerLow
                            border.width: 1
                            border.color: metaSearchIn.activeFocus ? Theme.primary : Theme.outlineVariant
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 6
                                DIcon { name: "tv"; size: 15; color: Theme.surfaceVariantText }
                                TextInput {
                                    id: metaSearchIn
                                    Layout.fillWidth: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true; selectByMouse: true
                                    onAccepted: ottMetadataModal.searchOnline()
                                }
                            }
                        }

                        Rectangle {
                            readonly property bool canSearch: !ottMetadataModal.searching && metaSearchIn.text.trim() !== ""
                            implicitWidth: searchMetaBtnRow.implicitWidth + 20
                            Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            clip: true
                            implicitHeight: 36
                            topLeftRadius: (metaSearchBtnM.containsMouse && canSearch) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (metaSearchBtnM.containsMouse && canSearch) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                            Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            color: (metaSearchBtnM.containsMouse && canSearch) ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                            opacity: canSearch ? 1.0 : 0.45

                            Row {
                                id: searchMetaBtnRow
                                anchors.centerIn: parent
                                spacing: 5
                                DIcon {
                                    name: "search"
                                    size: 15
                                    color: Theme.onPrimary || "#ffffff"
                                    visible: !ottMetadataModal.searching
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                DLoadingIndicator {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    visible: ottMetadataModal.searching
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                StyledText {
                                    text: "Search"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                    color: Theme.onPrimary || "#ffffff"
                                    visible: !ottMetadataModal.searching
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: metaSearchBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: parent.canSearch
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: ottMetadataModal.searchOnline()
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: ottMetadataModal.statusMsg !== ""
                        text: ottMetadataModal.statusMsg
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.primary
                        wrapMode: Text.WordWrap
                    }

                    // Search Result Picker (animated expand/collapse)
                    Item {
                        Layout.fillWidth: true
                        readonly property bool showDD: ottMetadataModal.searchResults.length > 1
                        Layout.preferredHeight: showDD ? resultDD.implicitHeight : 0
                        opacity: showDD ? 1.0 : 0.0
                        clip: true
                        Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }

                        DDropdown {
                            id: resultDD
                            width: parent.width
                        options: {
                            const opts = [];
                            for (let i = 0; i < ottMetadataModal.searchResults.length; i++) {
                                const r = ottMetadataModal.searchResults[i];
                                const tag = r.mediaType === "movie" ? " • Movie" : "";
                                opts.push((r.title || "Untitled") + (r.premiered ? (" (" + r.premiered + ")") : "") + tag);
                            }
                            return opts;
                        }
                        currentValue: {
                            if (ottMetadataModal.selectedResultIdx >= 0 && ottMetadataModal.selectedResultIdx < ottMetadataModal.searchResults.length) {
                                const r = ottMetadataModal.searchResults[ottMetadataModal.selectedResultIdx];
                                const tag = r.mediaType === "movie" ? " • Movie" : "";
                                return (r.title || "Untitled") + (r.premiered ? (" (" + r.premiered + ")") : "") + tag;
                            }
                            return "";
                        }
                        onValueChanged: val => {
                            if (ottMetadataModal._syncingDropdowns) return;
                            for (let i = 0; i < ottMetadataModal.searchResults.length; i++) {
                                const r = ottMetadataModal.searchResults[i];
                                const tag = r.mediaType === "movie" ? " • Movie" : "";
                                const label = (r.title || "Untitled") + (r.premiered ? (" (" + r.premiered + ")") : "") + tag;
                                if (label === val && i !== ottMetadataModal.selectedResultIdx) {
                                    ottMetadataModal.selectedResultIdx = i;
                                    if (r.title) metaTitleIn.text = r.title;
                                    metaDescIn.text = r.description || "";
                                    metaCoverIn.text = r.coverUrl || "";
                                    metaGenresIn.text = r.genres || "";
                                    metaCountryIn.text = r.country || "";
                                    metaPremieredIn.text = r.premiered || "";
                                    metaStartIn.text = r.startDate || "";
                                    metaDurationIn.text = r.duration || "";
                                    metaEpisodesIn.text = r.episodes || "";
                                    metaScoreIn.text = r.score || "";
                                    metaStudiosIn.text = r.studios || "";
                                    ottMetadataModal.availableSeasons = [];
                                    ottMetadataModal.baseShowResult = Object.assign({}, r, { selectedSeason: 0 });
                                    ottMetadataModal._syncingDropdowns = true;
                                    ottMetadataModal._syncDropdownLabels();
                                    ottMetadataModal._syncingDropdowns = false;
                                    const scriptPath = Qt.resolvedUrl("../../scripts/fetch_metadata.py").toString().replace(/^file:\/\//, "");
                                    if (r.linkPath) {
                                        metaSearchProc.running = false;
                                        metaSearchProc.mode = "detail";
                                        ottMetadataModal.searching = true;
                                        ottMetadataModal.statusMsg = "Loading TMDB details & seasons...";
                                        metaSearchProc.command = ["python3", scriptPath, "--type", "nonanime", "--tmdb-detail", r.linkPath, "--base-title", r.title || ""];
                                        metaSearchProc.running = true;
                                    } else if (r.tvdbSlug) {
                                        metaSearchProc.running = false;
                                        metaSearchProc.mode = "detail";
                                        ottMetadataModal.searching = true;
                                        ottMetadataModal.statusMsg = "Loading TheTVDB seasons...";
                                        metaSearchProc.command = ["python3", scriptPath, "--type", "nonanime", "--tvdb-detail", r.tvdbSlug, "--base-title", r.title || ""];
                                        metaSearchProc.running = true;
                                    } else if (r.livechartId) {
                                        metaSearchProc.running = false;
                                        metaSearchProc.mode = "detail";
                                        ottMetadataModal.searching = true;
                                        ottMetadataModal.statusMsg = "Loading LiveChart details...";
                                        metaSearchProc.command = ["python3", scriptPath, "--type", "anime", "--livechart-detail", r.livechartId, "--base-title", r.title || ""];
                                        metaSearchProc.running = true;
                                    } else if (r.malUrl) {
                                        metaSearchProc.running = false;
                                        metaSearchProc.mode = "detail";
                                        ottMetadataModal.searching = true;
                                        ottMetadataModal.statusMsg = "Loading MAL details...";
                                        metaSearchProc.command = ["python3", scriptPath, "--type", "anime", "--mal-detail", r.malUrl, "--base-title", r.title || ""];
                                        metaSearchProc.running = true;
                                    }
                                    break;
                                }
                            }
                        }
                        }
                    }

                    // Season Picker (animated expand/collapse)
                    Item {
                        Layout.fillWidth: true
                        readonly property bool showDD: ottMetadataModal.availableSeasons.length > 1
                        Layout.preferredHeight: showDD ? seasonDD.implicitHeight : 0
                        opacity: showDD ? 1.0 : 0.0
                        clip: true
                        Behavior on Layout.preferredHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }

                        DDropdown {
                            id: seasonDD
                            width: parent.width
                        options: {
                            const opts = ["All / Series Overview"];
                            for (let i = 0; i < ottMetadataModal.availableSeasons.length; i++) {
                                opts.push(ottMetadataModal.availableSeasons[i].name || ("Season " + ottMetadataModal.availableSeasons[i].number));
                            }
                            return opts;
                        }
                        currentValue: {
                            const sel = ottMetadataModal.baseShowResult ? (ottMetadataModal.baseShowResult.selectedSeason || 0) : 0;
                            if (sel > 0) {
                                const found = ottMetadataModal.availableSeasons.find(s => s.number === sel);
                                if (found) return found.name || ("Season " + found.number);
                            }
                            return "All / Series Overview";
                        }
                        onValueChanged: val => {
                            if (ottMetadataModal._syncingDropdowns) return;
                            if (val === "All / Series Overview") {
                                const b = ottMetadataModal.baseShowResult || {};
                                ottMetadataModal.baseShowResult = Object.assign({}, b, { selectedSeason: 0 });
                                if (b.title) metaTitleIn.text = b.title;
                                if (b.description) metaDescIn.text = b.description;
                                if (b.coverUrl) metaCoverIn.text = b.coverUrl;
                                if (b.startDate) metaStartIn.text = b.startDate;
                                if (b.premiered) metaPremieredIn.text = b.premiered;
                                if (b.episodes) metaEpisodesIn.text = b.episodes;
                                ottMetadataModal._syncingDropdowns = true;
                                seasonDD.currentValue = "All / Series Overview";
                                ottMetadataModal._syncingDropdowns = false;
                                return;
                            }
                            const found = ottMetadataModal.availableSeasons.find(s => (s.name || ("Season " + s.number)) === val);
                            if (found) {
                                ottMetadataModal.baseShowResult = Object.assign({}, ottMetadataModal.baseShowResult || {}, { selectedSeason: found.number || 0 });
                                ottMetadataModal._syncingDropdowns = true;
                                seasonDD.currentValue = found.name || ("Season " + found.number);
                                ottMetadataModal._syncingDropdowns = false;
                                if (found.title) metaTitleIn.text = found.title;
                                if (found.description) metaDescIn.text = found.description;
                                if (found.coverUrl) metaCoverIn.text = found.coverUrl;
                                if (found.startDate) metaStartIn.text = found.startDate;
                                if (found.premiered) metaPremieredIn.text = found.premiered;
                                if (found.episodes) metaEpisodesIn.text = found.episodes;
                                if (found.tvdbSlug) {
                                    metaSearchProc.running = false;
                                    metaSearchProc.mode = "season";
                                    ottMetadataModal.searching = true;
                                    ottMetadataModal.statusMsg = "Loading Season " + found.number + " poster...";
                                    const scriptPath = Qt.resolvedUrl("../../scripts/fetch_metadata.py").toString().replace(/^file:\/\//, "");
                                    const baseT = (ottMetadataModal.baseShowResult && ottMetadataModal.baseShowResult.title) ? ottMetadataModal.baseShowResult.title : "";
                                    metaSearchProc.command = ["python3", scriptPath, "--type", "nonanime", "--tvdb-season", found.tvdbSlug + ":" + found.number, "--base-title", baseT];
                                    metaSearchProc.running = true;
                                } else if (found.livechartId) {
                                    metaSearchProc.running = false;
                                    metaSearchProc.mode = "season";
                                    ottMetadataModal.searching = true;
                                    ottMetadataModal.statusMsg = "Loading LiveChart details...";
                                    const scriptPath = Qt.resolvedUrl("../../scripts/fetch_metadata.py").toString().replace(/^file:\/\//, "");
                                    metaSearchProc.command = ["python3", scriptPath, "--type", "anime", "--livechart-detail", found.livechartId, "--base-title", found.title || ""];
                                    metaSearchProc.running = true;
                                }
                            }
                        }
                        }
                    }
                }

                // Right Panel: Metadata Fields + Full-width Actions
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 360
                    Layout.fillHeight: true
                    spacing: Theme.spacingM

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: metaFieldsCol.implicitHeight
                        clip: true

                        ColumnLayout {
                            id: metaFieldsCol
                            width: parent.width
                            spacing: 10

                        Row { spacing: 5; DIcon { name: "title"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Title"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 36; radius: 18; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaTitleIn.activeFocus ? Theme.primary : Theme.outlineVariant
                            TextInput { id: metaTitleIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true; selectByMouse: true }
                        }

                        Row { spacing: 5; DIcon { name: "notes"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Description"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 74; radius: 14; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaDescIn.activeFocus ? Theme.primary : Theme.outlineVariant
                            TextEdit { id: metaDescIn; anchors.fill: parent; anchors.margins: 10; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; wrapMode: TextEdit.Wrap; clip: true; selectByMouse: true }
                        }

                        Row { spacing: 5; DIcon { name: "image"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Playlist Cover URL / Path"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 36; topLeftRadius: 18; bottomLeftRadius: 18; topRightRadius: 6; bottomRightRadius: 6; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaPlCoverIn.activeFocus ? Theme.primary : Theme.outlineVariant
                                TextInput { id: metaPlCoverIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true; selectByMouse: true }
                            }
                            Rectangle {
                                implicitWidth: 40; implicitHeight: 36; topLeftRadius: plBrowseM.containsMouse ? 18 : 6; bottomLeftRadius: plBrowseM.containsMouse ? 18 : 6; topRightRadius: 18; bottomRightRadius: 18
                                Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: plBrowseM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow; border.width: 1; border.color: Theme.outlineVariant
                                DIcon { anchors.centerIn: parent; name: "folder"; size: 16; color: Theme.primary }
                                MouseArea { id: plBrowseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ottFileBrowser.targetField = "playlist"; ottFileBrowser.open(); } }
                            }
                        }

                        Row { spacing: 5; DIcon { name: "photo_library"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Poster Image URL / Path"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: 36; topLeftRadius: 18; bottomLeftRadius: 18; topRightRadius: 6; bottomRightRadius: 6; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaCoverIn.activeFocus ? Theme.primary : Theme.outlineVariant
                                TextInput { id: metaCoverIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true; selectByMouse: true }
                            }
                            Rectangle {
                                implicitWidth: 40; implicitHeight: 36; topLeftRadius: posterBrowseM.containsMouse ? 18 : 6; bottomLeftRadius: posterBrowseM.containsMouse ? 18 : 6; topRightRadius: 18; bottomRightRadius: 18
                                Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                color: posterBrowseM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow; border.width: 1; border.color: Theme.outlineVariant
                                DIcon { anchors.centerIn: parent; name: "folder"; size: 16; color: Theme.primary }
                                MouseArea { id: posterBrowseM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ottFileBrowser.targetField = "poster"; ottFileBrowser.open(); } }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: Theme.spacingS; rowSpacing: 6

                            Row { spacing: 5; DIcon { name: "calendar_today"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Start Date"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Row { spacing: 5; DIcon { name: "public"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Country"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaStartIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaStartIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaCountryIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaCountryIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }

                            Row { spacing: 5; DIcon { name: "category"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Genres"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Row { spacing: 5; DIcon { name: "event"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Premiered"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaGenresIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaGenresIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaPremieredIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaPremieredIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }

                            Row { spacing: 5; DIcon { name: "format_list_numbered"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Episodes"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Row { spacing: 5; DIcon { name: "star"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Score"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaEpisodesIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaEpisodesIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaScoreIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaScoreIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }

                            Row { spacing: 5; DIcon { name: "schedule"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Duration"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Row { spacing: 5; DIcon { name: "movie"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Studios"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaDurationIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaDurationIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 34; radius: 17; color: Theme.surfaceContainerLow; border.width: 1; border.color: metaStudiosIn.activeFocus ? Theme.primary : Theme.outlineVariant; TextInput { id: metaStudiosIn; anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; clip: true } }
                        }

                        // Fetched Tabs Preview & Include Toggles (always visible)
                        Row {
                            spacing: 5
                            DIcon { name: "tab"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Fetched Tabs (click to include/exclude)"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary }
                        }
                        StyledText {
                            visible: !tabsFlow.hasAnyTab
                            text: "No extra tabs fetched yet."
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.surfaceVariantText
                        }
                        Row {
                            id: tabsFlow
                            Layout.fillWidth: true
                            spacing: 3
                            readonly property int sCnt: ottMetadataModal.availableSeasons.length
                            readonly property int cCnt: ottMetadataModal.baseShowResult ? ottPlaylistContainer._asList(ottMetadataModal.baseShowResult.cast).length : 0
                            readonly property int crCnt: ottMetadataModal.baseShowResult ? ottPlaylistContainer._asList(ottMetadataModal.baseShowResult.crew).length : 0
                            readonly property int chCnt: ottMetadataModal.baseShowResult ? ottPlaylistContainer._asList(ottMetadataModal.baseShowResult.characters).length : 0
                            readonly property int mCnt: ottMetadataModal.baseShowResult ? ottPlaylistContainer._asList(ottMetadataModal.baseShowResult.media).length : 0
                            readonly property var activeTabs: {
                                const list = [];
                                if (sCnt > 0) list.push({ key: "seasons", label: "Seasons", cnt: sCnt, checked: ottMetadataModal.includeSeasons });
                                if (cCnt > 0) list.push({ key: "cast", label: "Cast", cnt: cCnt, checked: ottMetadataModal.includeCast });
                                if (crCnt > 0) list.push({ key: "crew", label: "Crew", cnt: crCnt, checked: ottMetadataModal.includeCrew });
                                if (chCnt > 0) list.push({ key: "characters", label: "Characters", cnt: chCnt, checked: ottMetadataModal.includeCharacters });
                                if (mCnt > 0) list.push({ key: "media", label: "Media", cnt: mCnt, checked: ottMetadataModal.includeMedia });
                                return list;
                            }
                            readonly property bool hasAnyTab: activeTabs.length > 0
                            visible: hasAnyTab

                            Repeater {
                                model: tabsFlow.activeTabs
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property bool isFirst: index === 0
                                    readonly property bool isLast: index === (tabsFlow.activeTabs.length - 1)
                                    readonly property real outerR: 14
                                    readonly property real innerR: 5
                                    implicitWidth: chipR.implicitWidth + 18
                                    implicitHeight: 28
                                    topLeftRadius: (isFirst || chipM.containsMouse) ? outerR : innerR
                                    bottomLeftRadius: (isFirst || chipM.containsMouse) ? outerR : innerR
                                    topRightRadius: (isLast || chipM.containsMouse) ? outerR : innerR
                                    bottomRightRadius: (isLast || chipM.containsMouse) ? outerR : innerR
                                    color: modelData.checked ? Theme.withAlpha(Theme.primary, 0.16) : (chipM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow)
                                    border.width: 1
                                    border.color: modelData.checked ? Theme.primary : Theme.outlineVariant
                                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                                    Row {
                                        id: chipR; anchors.centerIn: parent; spacing: 5
                                        DIcon { name: modelData.checked ? "check" : "close"; size: 13; color: modelData.checked ? Theme.primary : Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                        StyledText { text: modelData.label + " (" + modelData.cnt + ")"; font.pixelSize: 11; font.weight: Font.Medium; color: modelData.checked ? Theme.primary : Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea {
                                        id: chipM
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.key === "seasons") ottMetadataModal.includeSeasons = !ottMetadataModal.includeSeasons;
                                            else if (modelData.key === "cast") ottMetadataModal.includeCast = !ottMetadataModal.includeCast;
                                            else if (modelData.key === "crew") ottMetadataModal.includeCrew = !ottMetadataModal.includeCrew;
                                            else if (modelData.key === "characters") ottMetadataModal.includeCharacters = !ottMetadataModal.includeCharacters;
                                            else if (modelData.key === "media") ottMetadataModal.includeMedia = !ottMetadataModal.includeMedia;
                                        }
                                    }
                                }
                            }
                        }
                    }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            topLeftRadius: 19; bottomLeftRadius: 19
                            topRightRadius: metaCancelM2.containsMouse ? 19 : 6
                            bottomRightRadius: metaCancelM2.containsMouse ? 19 : 6
                            Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            color: metaCancelM2.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow
                            border.width: 1; border.color: Theme.outlineVariant
                            Row {
                                id: cancelMetaRow; anchors.centerIn: parent; spacing: 6
                                DIcon { name: "close"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                id: metaCancelM2
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const pl = ottMetadataModal.targetPlaylist;
                                    if (pl) {
                                        const next = Object.assign({}, SettingsData.playlistMetadata || {});
                                        next[pl] = Object.assign({}, next[pl] || {}, { autoMetaDismissed: true });
                                        SettingsData.playlistMetadata = next;
                                    }
                                    ottMetadataModal.close();
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            topLeftRadius: metaSaveM2.containsMouse ? 19 : 6
                            bottomLeftRadius: metaSaveM2.containsMouse ? 19 : 6
                            topRightRadius: 19; bottomRightRadius: 19
                            Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            color: metaSaveM2.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                            Row {
                                id: saveMetaRow; anchors.centerIn: parent; spacing: 6
                                DIcon { name: "check"; size: 16; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Save"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: metaSaveM2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ottMetadataModal.saveMeta() }
                        }
                    }
                }
            }
        }
    }

    FileDialog {
        id: ottFileBrowser
        property string targetField: "poster"
        title: targetField === "playlist" ? "Select Playlist Cover" : "Select Poster Image"
        nameFilters: ["Image files (*.png *.jpg *.jpeg *.webp *.avif)"]
        onAccepted: {
            const path = selectedFile.toString().replace(/^file:\/\//, "");
            if (!path) return;
            if (targetField === "playlist") metaPlCoverIn.text = path;
            else metaCoverIn.text = path;
        }
    }

    // Media Tab Right-Click Context Menu
    Popup {
        id: mediaContextMenu
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 10
        width: 248
        property string targetUrl: ""

        function openFor(url, px, py) {
            targetUrl = url || "";
            if (!targetUrl) return;
            const ov = Overlay.overlay;
            const maxX = ov ? Math.max(8, ov.width - width - 8) : px;
            const maxY = ov ? Math.max(8, ov.height - implicitHeight - 8) : py;
            x = Math.max(8, Math.min(px, maxX));
            y = Math.max(8, Math.min(py, maxY));
            open();
        }

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 140; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 100; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 100; easing.type: Easing.InCubic }
        }

        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainer, 0.88)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
        }

        contentItem: ColumnLayout {
            spacing: 2

            // Item 1: Set as season poster
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                readonly property real pillR: height / 2
                readonly property bool isPill: setPosterM.containsMouse
                topLeftRadius: isPill ? pillR : Theme.cornerRadiusL
                topRightRadius: isPill ? pillR : Theme.cornerRadiusL
                bottomLeftRadius: isPill ? pillR : 6
                bottomRightRadius: isPill ? pillR : 6
                Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on color { DColorAnim { duration: Style.shortDuration } }
                color: setPosterM.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55)
                border.width: 1
                border.color: setPosterM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    DIcon { name: "image"; size: 18; color: setPosterM.containsMouse ? Theme.primary : Theme.surfaceText }
                    StyledText { Layout.fillWidth: true; text: "Set as season poster"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: setPosterM.containsMouse ? Theme.primary : Theme.surfaceText; elide: Text.ElideRight }
                }
                MouseArea {
                    id: setPosterM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const pl = ottPlaylistContainer.plName;
                        const url = mediaContextMenu.targetUrl;
                        mediaContextMenu.close();
                        if (!pl || !url) return;
                        const next = Object.assign({}, SettingsData.playlistMetadata || {});
                        const cur = Object.assign({}, next[pl] || {}, { coverUrl: url });
                        if (cur.seasons && typeof cur.seasons.length === "number") {
                            const sArr = Array.prototype.slice.call(cur.seasons);
                            const selNum = cur.selectedSeason || 0;
                            for (let i = 0; i < sArr.length; i++) {
                                if ((sArr[i].linkedPlaylist && sArr[i].linkedPlaylist === pl) || (selNum > 0 && sArr[i].number === selNum)) {
                                    sArr[i] = Object.assign({}, sArr[i], { coverUrl: url, image: url });
                                }
                            }
                            cur.seasons = sArr;
                            for (let i = 0; i < sArr.length; i++) {
                                const lp = sArr[i].linkedPlaylist;
                                if (lp && lp !== pl && next[lp]) {
                                    next[lp] = Object.assign({}, next[lp], { seasons: sArr });
                                }
                            }
                        }
                        next[pl] = cur;
                        SettingsData.playlistMetadata = next;
                        VideoService.cacheCustomImage(url, function(cached) {
                            if (cached && cached !== url) {
                                const upd = Object.assign({}, SettingsData.playlistMetadata || {});
                                if (upd[pl]) {
                                    const updPl = Object.assign({}, upd[pl], { coverUrl: cached });
                                    if (updPl.seasons && typeof updPl.seasons.length === "number") {
                                        const sArr2 = Array.prototype.slice.call(updPl.seasons);
                                        const selNum2 = updPl.selectedSeason || 0;
                                        for (let i = 0; i < sArr2.length; i++) {
                                            if ((sArr2[i].linkedPlaylist && sArr2[i].linkedPlaylist === pl) || (selNum2 > 0 && sArr2[i].number === selNum2)) {
                                                sArr2[i] = Object.assign({}, sArr2[i], { coverUrl: cached, image: cached });
                                            }
                                        }
                                        updPl.seasons = sArr2;
                                        for (let i = 0; i < sArr2.length; i++) {
                                            const lp = sArr2[i].linkedPlaylist;
                                            if (lp && lp !== pl && upd[lp]) {
                                                upd[lp] = Object.assign({}, upd[lp], { seasons: sArr2 });
                                            }
                                        }
                                    }
                                    upd[pl] = updPl;
                                    SettingsData.playlistMetadata = upd;
                                }
                            }
                        });
                    }
                }
            }

            // Item 2: Set as season playlist cover
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                readonly property real pillR: height / 2
                readonly property bool isPill: setCoverM.containsMouse
                topLeftRadius: isPill ? pillR : 6
                topRightRadius: isPill ? pillR : 6
                bottomLeftRadius: isPill ? pillR : Theme.cornerRadiusL
                bottomRightRadius: isPill ? pillR : Theme.cornerRadiusL
                Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on color { DColorAnim { duration: Style.shortDuration } }
                color: setCoverM.containsMouse ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55)
                border.width: 1
                border.color: setCoverM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    DIcon { name: "wallpaper"; size: 18; color: setCoverM.containsMouse ? Theme.primary : Theme.surfaceText }
                    StyledText { Layout.fillWidth: true; text: "Set as season playlist cover"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: setCoverM.containsMouse ? Theme.primary : Theme.surfaceText; elide: Text.ElideRight }
                }
                MouseArea {
                    id: setCoverM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const pl = ottPlaylistContainer.plName;
                        const url = mediaContextMenu.targetUrl;
                        mediaContextMenu.close();
                        if (!pl || !url) return;
                        VideoService.setCustomPlaylistThumbnail(pl, url);
                        const next = Object.assign({}, SettingsData.playlistMetadata || {});
                        if (next[pl]) {
                            next[pl] = Object.assign({}, next[pl], { useFirstVideoThumb: false });
                            SettingsData.playlistMetadata = next;
                        }
                    }
                }
            }
        }
    }

    // Link Season to Playlist Popup
    Popup {
        id: linkSeasonPopup
        anchors.centerIn: Overlay.overlay
        width: 440
        padding: 20
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.92); border.width: 1; border.color: Theme.withAlpha(Theme.outlineVariant, 0.4) }

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.94; duration: 120; easing.type: Easing.InCubic }
        }

        property var targetSeason: ({})
        property var availablePlaylists: []
        property string searchQuery: ""
        readonly property var filteredPlaylists: {
            const q = searchQuery.trim().toLowerCase();
            return q ? availablePlaylists.filter(n => n.toLowerCase().indexOf(q) !== -1) : availablePlaylists;
        }
        property string pendingFetchPl: ""
        property int pendingFetchSeason: 0
        onClosed: searchQuery = ""

        Process {
            id: linkSeasonFetchProc
            property string outBuf: ""
            stdout: SplitParser {
                onRead: data => { linkSeasonFetchProc.outBuf += data + "\n"; }
            }
            onExited: (exitCode) => {
                const raw = linkSeasonFetchProc.outBuf.trim();
                linkSeasonFetchProc.outBuf = "";
                const pl = linkSeasonPopup.pendingFetchPl;
                const sNum = linkSeasonPopup.pendingFetchSeason;
                if (exitCode !== 0 || !raw || !pl) return;
                try {
                    const parsed = JSON.parse(raw);
                    const d = Array.isArray(parsed) ? (parsed[0] || {}) : parsed;
                    if (!d || typeof d !== "object") return;
                    const next = Object.assign({}, SettingsData.playlistMetadata || {});
                    const cur = next[pl] || {};
                    const fetchedCover = d.coverUrl || d.image || cur.coverUrl || "";
                    const fetchedMedia = (Array.isArray(d.media) && d.media.length > 0) ? d.media : (cur.media || []);
                    const updatedCur = Object.assign({}, cur, {
                        title: d.title || cur.title || "",
                        description: d.description || cur.description || "",
                        coverUrl: fetchedCover,
                        startDate: d.startDate || cur.startDate || "",
                        premiered: d.premiered || cur.premiered || "",
                        genres: d.genres || cur.genres || "",
                        country: d.country || cur.country || "",
                        duration: d.duration || cur.duration || "",
                        episodes: d.episodes || cur.episodes || "",
                        score: d.score || cur.score || "",
                        studios: d.studios || cur.studios || "",
                        media: fetchedMedia,
                        useFirstVideoThumb: fetchedCover === "" ? (cur.useFirstVideoThumb !== false) : false
                    });
                    if (updatedCur.seasons && typeof updatedCur.seasons.length === "number") {
                        const sArr = Array.prototype.slice.call(updatedCur.seasons);
                        for (let i = 0; i < sArr.length; i++) {
                            if ((sNum > 0 && sArr[i].number === sNum) || (sArr[i].linkedPlaylist && sArr[i].linkedPlaylist === pl)) {
                                sArr[i] = Object.assign({}, sArr[i], {
                                    title: d.title || sArr[i].title || "",
                                    description: d.description || sArr[i].description || "",
                                    coverUrl: d.coverUrl || sArr[i].coverUrl || "",
                                    image: d.coverUrl || d.image || sArr[i].image || "",
                                    startDate: d.startDate || sArr[i].startDate || "",
                                    premiered: d.premiered || sArr[i].premiered || "",
                                    episodes: d.episodes || sArr[i].episodes || ""
                                });
                            }
                        }
                        updatedCur.seasons = sArr;
                        // Sync updated seasons list across all sibling linked playlists
                        for (let i = 0; i < sArr.length; i++) {
                            const lp = sArr[i].linkedPlaylist;
                            if (lp && lp !== pl && next[lp]) {
                                next[lp] = Object.assign({}, next[lp], { seasons: sArr });
                            }
                        }
                    }
                    next[pl] = updatedCur;
                    SettingsData.playlistMetadata = next;

                    // Pick a horizontal cover from fetched media if available, and cache the poster image
                    let foundHoriz = "";
                    for (let i = 0; i < fetchedMedia.length; i++) {
                        const mi = fetchedMedia[i];
                        if (mi && mi.orientation === "landscape" && mi.url) {
                            foundHoriz = mi.url;
                            break;
                        }
                    }
                    if (foundHoriz !== "") {
                        VideoService.setCustomPlaylistThumbnail(pl, foundHoriz);
                    }
                    if (d.coverUrl) {
                        VideoService.cacheCustomImage(d.coverUrl, function(cached) {
                            if (cached && cached !== d.coverUrl) {
                                const upd = Object.assign({}, SettingsData.playlistMetadata || {});
                                if (upd[pl]) {
                                    const updPl = Object.assign({}, upd[pl], { coverUrl: cached });
                                    if (updPl.seasons && typeof updPl.seasons.length === "number") {
                                        const sArr2 = Array.prototype.slice.call(updPl.seasons);
                                        for (let i = 0; i < sArr2.length; i++) {
                                            if ((sNum > 0 && sArr2[i].number === sNum) || (sArr2[i].linkedPlaylist && sArr2[i].linkedPlaylist === pl)) {
                                                sArr2[i] = Object.assign({}, sArr2[i], { coverUrl: cached, image: cached });
                                            }
                                        }
                                        updPl.seasons = sArr2;
                                        for (let i = 0; i < sArr2.length; i++) {
                                            const lp = sArr2[i].linkedPlaylist;
                                            if (lp && lp !== pl && upd[lp]) {
                                                upd[lp] = Object.assign({}, upd[lp], { seasons: sArr2 });
                                            }
                                        }
                                    }
                                    upd[pl] = updPl;
                                    SettingsData.playlistMetadata = upd;
                                }
                            }
                        });
                    }
                } catch (e) {}
            }
        }

        function openFor(seasonObj) {
            targetSeason = seasonObj || ({});
            const allNames = Object.keys(VideoService.customPlaylists || {});
            const used = new Set();
            const metaMap = SettingsData.playlistMetadata || {};
            for (const k in metaMap) {
                const m = metaMap[k];
                if (m && m.seasons && typeof m.seasons.length === "number") {
                    for (let i = 0; i < m.seasons.length; i++) {
                        if (m.seasons[i].linkedPlaylist) used.add(m.seasons[i].linkedPlaylist);
                    }
                }
            }
            const curPl = ottPlaylistContainer.plName;
            availablePlaylists = allNames.filter(n => n !== curPl && !used.has(n));
            searchQuery = "";
            linkPlSearchIn.text = "";
            open();
        }

        contentItem: ColumnLayout {
            width: linkSeasonPopup.availableWidth
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                DIcon { name: "link"; size: 22; color: Theme.primary }
                Item {
                    id: linkTitleClip
                    Layout.fillWidth: true
                    implicitHeight: linkTitleTxt.implicitHeight
                    clip: true
                    readonly property real overflow: Math.max(0, linkTitleTxt.implicitWidth - width)
                    readonly property bool shouldScroll: overflow > 2 && linkSeasonPopup.visible
                    StyledText {
                        id: linkTitleTxt
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Link " + (linkSeasonPopup.targetSeason.name || "Season") + " to Playlist"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.DemiBold
                        color: Theme.surfaceText
                        wrapMode: Text.NoWrap
                        x: 0
                        SequentialAnimation on x {
                            running: linkTitleClip.shouldScroll
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) linkTitleTxt.x = 0
                            PauseAnimation { duration: 900 }
                            NumberAnimation {
                                to: -linkTitleClip.overflow
                                duration: Math.max(1200, Math.round(linkTitleClip.overflow * 28))
                                easing.type: Easing.InOutQuad
                            }
                            PauseAnimation { duration: 900 }
                            NumberAnimation {
                                to: 0
                                duration: Math.max(800, Math.round(linkTitleClip.overflow * 18))
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }
                }
            }

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: linkPlSearchIn.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.35)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8
                    DIcon { name: "search"; size: 17; color: Theme.surfaceVariantText }
                    TextInput {
                        id: linkPlSearchIn
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        onTextChanged: linkSeasonPopup.searchQuery = text
                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search playlists..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                            visible: !linkPlSearchIn.text && !linkPlSearchIn.activeFocus
                        }
                    }
                    DIcon {
                        name: "close"
                        size: 16
                        color: Theme.surfaceVariantText
                        visible: linkPlSearchIn.text.length > 0
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: linkPlSearchIn.text = ""
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 280

                StyledText {
                    anchors.centerIn: parent
                    visible: linkSeasonPopup.filteredPlaylists.length === 0
                    text: linkSeasonPopup.searchQuery.trim() ? "No matching playlists" : "No unlinked playlists available."
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                ListView {
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    model: linkSeasonPopup.filteredPlaylists
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === ListView.view.count - 1
                        readonly property bool isPill: plLinkItemM.containsMouse
                        readonly property real pillR: height / 2
                        readonly property string thumb: addToPlaylistPopup.playlistThumb(modelData)

                        width: ListView.view.width
                        height: 56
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

                        color: plLinkItemM.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55)
                        border.width: 1
                        border.color: plLinkItemM.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : M3E.stroke(Theme.outlineVariant, M3E.strokeDivider)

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
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }
                                DIcon {
                                    anchors.centerIn: parent
                                    visible: !thumb
                                    name: "playlist_play"
                                    size: 18
                                    color: plLinkItemM.containsMouse ? Theme.primary : Theme.surfaceVariantText
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Item {
                                    id: linkPlNameClip
                                    Layout.fillWidth: true
                                    implicitHeight: linkPlNameTxt.implicitHeight
                                    clip: true
                                    readonly property real overflow: Math.max(0, linkPlNameTxt.implicitWidth - width)
                                    readonly property bool shouldScroll: overflow > 2 && linkSeasonPopup.visible
                                    StyledText {
                                        id: linkPlNameTxt
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData
                                        font.pixelSize: Theme.fontSizeMedium - 1
                                        font.weight: Font.Medium
                                        color: plLinkItemM.containsMouse ? Theme.primary : Theme.surfaceText
                                        wrapMode: Text.NoWrap
                                        x: 0
                                        SequentialAnimation on x {
                                            running: linkPlNameClip.shouldScroll
                                            loops: Animation.Infinite
                                            onRunningChanged: if (!running) linkPlNameTxt.x = 0
                                            PauseAnimation { duration: 900 }
                                            NumberAnimation {
                                                to: -linkPlNameClip.overflow
                                                duration: Math.max(1200, Math.round(linkPlNameClip.overflow * 28))
                                                easing.type: Easing.InOutQuad
                                            }
                                            PauseAnimation { duration: 900 }
                                            NumberAnimation {
                                                to: 0
                                                duration: Math.max(800, Math.round(linkPlNameClip.overflow * 18))
                                                easing.type: Easing.InOutQuad
                                            }
                                        }
                                    }
                                }
                                StyledText {
                                    text: ((VideoService.customPlaylists[modelData] || []).length) + " videos"
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    color: Theme.surfaceVariantText
                                }
                            }

                            DIcon {
                                name: "link"
                                size: 18
                                color: plLinkItemM.containsMouse ? Theme.primary : Theme.surfaceVariantText
                            }
                        }

                        MouseArea {
                            id: plLinkItemM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const curPl = ottPlaylistContainer.plName;
                            const next = Object.assign({}, SettingsData.playlistMetadata || {});
                            if (next[curPl] && next[curPl].seasons && typeof next[curPl].seasons.length === "number") {
                                const updatedSeasons = Array.prototype.slice.call(next[curPl].seasons);
                                let curSelSeason = next[curPl].selectedSeason || 0;
                                if (curSelSeason <= 0) {
                                    const sm = (next[curPl].title || curPl).match(/(?:season|s)\s*0*(\d+)/i);
                                    if (sm) curSelSeason = parseInt(sm[1], 10) || 0;
                                }
                                for (let i = 0; i < updatedSeasons.length; i++) {
                                    if (updatedSeasons[i].number === linkSeasonPopup.targetSeason.number) {
                                        updatedSeasons[i] = Object.assign({}, updatedSeasons[i], { linkedPlaylist: modelData });
                                    } else if (curSelSeason > 0 && updatedSeasons[i].number === curSelSeason && !updatedSeasons[i].linkedPlaylist) {
                                        updatedSeasons[i] = Object.assign({}, updatedSeasons[i], { linkedPlaylist: curPl });
                                    }
                                }
                                next[curPl] = Object.assign({}, next[curPl], { seasons: updatedSeasons });

                                // Auto-populate metadata for the linked season playlist
                                const sObj = linkSeasonPopup.targetSeason || {};
                                const parentMeta = next[curPl];
                                const baseTitle = (parentMeta.title || curPl).replace(/\s*-\s*Season\s*\d+$/i, "").trim();
                                next[modelData] = Object.assign({}, next[modelData] || {}, {
                                    title: sObj.title || (baseTitle + " - " + (sObj.name || ("Season " + sObj.number))),
                                    description: sObj.description || parentMeta.description || "",
                                    coverUrl: sObj.coverUrl || sObj.image || parentMeta.coverUrl || "",
                                    startDate: sObj.startDate || parentMeta.startDate || "",
                                    premiered: sObj.premiered || parentMeta.premiered || "",
                                    genres: parentMeta.genres || "",
                                    country: parentMeta.country || "",
                                    duration: parentMeta.duration || "",
                                    episodes: sObj.episodes || parentMeta.episodes || "",
                                    score: parentMeta.score || "",
                                    studios: parentMeta.studios || "",
                                    searchQuery: parentMeta.searchQuery || baseTitle,
                                    isAnimeSearch: parentMeta.isAnimeSearch !== undefined ? parentMeta.isAnimeSearch : true,
                                    selectedSeason: sObj.number || 0,
                                    includeSeasons: parentMeta.includeSeasons !== false,
                                    includeCast: parentMeta.includeCast !== false,
                                    includeCrew: parentMeta.includeCrew !== false,
                                    includeCharacters: parentMeta.includeCharacters !== false,
                                    includeMedia: parentMeta.includeMedia !== false,
                                    useFirstVideoThumb: false,
                                    seasons: updatedSeasons,
                                    cast: parentMeta.cast || [],
                                    crew: parentMeta.crew || [],
                                    characters: parentMeta.characters || [],
                                    media: parentMeta.media || []
                                });

                                for (let i = 0; i < updatedSeasons.length; i++) {
                                    const lp = updatedSeasons[i].linkedPlaylist;
                                    if (lp && lp !== curPl && lp !== modelData) {
                                        next[lp] = Object.assign({}, next[lp] || {}, { seasons: updatedSeasons });
                                    }
                                }

                                SettingsData.playlistMetadata = next;

                                // Fetch full season-specific metadata (and cover/media) in the background
                                const q = parentMeta.searchQuery || baseTitle;
                                const isAni = parentMeta.isAnimeSearch !== undefined ? parentMeta.isAnimeSearch : true;
                                const prio = isAni ? (SettingsData.ottAnimeProviderPriority || "jikan") : (SettingsData.ottNonAnimeProviderPriority || "tmdb");
                                const scriptPath = Qt.resolvedUrl("../../scripts/fetch_metadata.py").toString().replace(/^file:\/\//, "");
                                linkSeasonPopup.pendingFetchPl = modelData;
                                linkSeasonPopup.pendingFetchSeason = sObj.number || 0;
                                linkSeasonFetchProc.outBuf = "";
                                if (sObj.livechartId) {
                                    linkSeasonFetchProc.command = ["python3", scriptPath, "--type", "anime", "--livechart-detail", String(sObj.livechartId), "--base-title", sObj.title || sObj.name || ""];
                                    linkSeasonFetchProc.running = true;
                                } else if (sObj.tvdbSlug && (sObj.number || 0) > 0) {
                                    linkSeasonFetchProc.command = ["python3", scriptPath, "--type", "nonanime", "--tvdb-season", sObj.tvdbSlug + ":" + sObj.number, "--base-title", baseTitle];
                                    linkSeasonFetchProc.running = true;
                                } else if (sObj.malUrl) {
                                    linkSeasonFetchProc.command = ["python3", scriptPath, "--type", "anime", "--mal-detail", sObj.malUrl, "--base-title", sObj.title || sObj.name || ""];
                                    linkSeasonFetchProc.running = true;
                                } else if (q || sObj.name || sObj.title) {
                                    const searchStr = sObj.name || sObj.title || (q + ((sObj.number || 0) > 0 ? (" Season " + sObj.number) : ""));
                                    linkSeasonFetchProc.command = ["python3", scriptPath, "--type", isAni ? "anime" : "nonanime", "--priority", prio, searchStr];
                                    linkSeasonFetchProc.running = true;
                                }
                            }
                            linkSeasonPopup.close();
                        }
                    }
                }
            }
            }

            // Cancel button
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 20
                color: cancelLinkPlMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.error, 0.12)
                border.width: 1
                border.color: Theme.error
                scale: cancelLinkPlMouse.pressed ? 0.96 : 1.0
                Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                Behavior on color { DColorAnim { duration: Style.shortDuration } }
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6
                    DIcon { name: "close"; size: 16; color: Theme.error }
                    StyledText { text: "Cancel"; font.pixelSize: Style.fontSizeSmall; font.weight: Font.Medium; color: Theme.error }
                }
                MouseArea {
                    id: cancelLinkPlMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: linkSeasonPopup.close()
                }
            }
        }
    }

    Popup {
        id: playlistBookmarksPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(480, (Overlay.overlay ? Overlay.overlay.width : 600) - 48)
        height: Math.min(520, (Overlay.overlay ? Overlay.overlay.height : 600) - 48)
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.surfaceContainerHigh; border.width: 1; border.color: Theme.outlineVariant }

        property string targetPl: ""
        readonly property var bookmarks: targetPl ? VideoService.getBookmarksForPlaylist(targetPl) : []

        function openFor(plName) {
            targetPl = plName || "";
            open();
        }

        contentItem: ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                DIcon { name: "bookmarks"; size: 20; color: Theme.primary }
                StyledText {
                    Layout.fillWidth: true
                    text: "Bookmarked Sections (" + playlistBookmarksPopup.bookmarks.length + ")"
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }
            }

            StyledText {
                visible: playlistBookmarksPopup.bookmarks.length === 0
                text: "No bookmarked sections yet. Right-click inside the player to set start & end markers."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 3
                model: playlistBookmarksPopup.bookmarks
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === (playlistBookmarksPopup.bookmarks.length - 1)
                    width: ListView.view.width
                    height: 54
                    topLeftRadius: (isFirst || bmRowM.containsMouse) ? 16 : 6
                    topRightRadius: (isFirst || bmRowM.containsMouse) ? 16 : 6
                    bottomLeftRadius: (isLast || bmRowM.containsMouse) ? 16 : 6
                    bottomRightRadius: (isLast || bmRowM.containsMouse) ? 16 : 6
                    color: bmRowM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow
                    border.width: 1
                    border.color: bmRowM.containsMouse ? Theme.primary : Theme.outlineVariant

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: Style.shortDuration } }
                    Behavior on border.color { DColorAnim { duration: Style.shortDuration } }

                    MouseArea {
                        id: bmRowM
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                editBookmarkPopup.openFor(modelData);
                            } else {
                                playlistBookmarksPopup.close();
                                VideoService.playBookmark(modelData.path, modelData.startMs, modelData.endMs, modelData.name);
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 10
                        DIcon { name: "bookmark"; size: 16; color: Theme.primary }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Item {
                                id: bmTitleClip
                                Layout.fillWidth: true
                                implicitHeight: bmTitleTxt.implicitHeight
                                clip: true
                                readonly property real overflow: Math.max(0, bmTitleTxt.implicitWidth - width)
                                readonly property bool shouldScroll: overflow > 2 && playlistBookmarksPopup.visible

                                StyledText {
                                    id: bmTitleTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: 0
                                    text: modelData.name
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                    wrapMode: Text.NoWrap
                                    maximumLineCount: 1

                                    SequentialAnimation on x {
                                        running: bmTitleClip.shouldScroll
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) bmTitleTxt.x = 0
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: -bmTitleClip.overflow
                                            duration: Math.max(1200, Math.round(bmTitleClip.overflow * 28))
                                            easing.type: Easing.InOutQuad
                                        }
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: 0
                                            duration: Math.max(800, Math.round(bmTitleClip.overflow * 18))
                                            easing.type: Easing.InOutQuad
                                        }
                                    }
                                }
                            }
                            Item {
                                id: bmSubClip
                                Layout.fillWidth: true
                                implicitHeight: bmSubTxt.implicitHeight
                                clip: true
                                readonly property real overflow: Math.max(0, bmSubTxt.implicitWidth - width)
                                readonly property bool shouldScroll: overflow > 2 && playlistBookmarksPopup.visible

                                StyledText {
                                    id: bmSubTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: 0
                                    text: VideoService.formatTime(modelData.startMs) + " → " + VideoService.formatTime(modelData.endMs) + " • " + modelData.fileName
                                    font.pixelSize: 11
                                    color: Theme.surfaceVariantText
                                    wrapMode: Text.NoWrap
                                    maximumLineCount: 1

                                    SequentialAnimation on x {
                                        running: bmSubClip.shouldScroll
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) bmSubTxt.x = 0
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: -bmSubClip.overflow
                                            duration: Math.max(1200, Math.round(bmSubClip.overflow * 28))
                                            easing.type: Easing.InOutQuad
                                        }
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation {
                                            to: 0
                                            duration: Math.max(800, Math.round(bmSubClip.overflow * 18))
                                            easing.type: Easing.InOutQuad
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: bmDelM.containsMouse ? Theme.errorContainer : "transparent"
                            Behavior on color { DColorAnim { duration: Style.shortDuration } }
                            DIcon { anchors.centerIn: parent; name: "delete"; size: 15; color: bmDelM.containsMouse ? Theme.error : Theme.surfaceVariantText }
                            MouseArea {
                                id: bmDelM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: VideoService.removeBookmark(modelData.path, modelData.indexInVideo)
                            }
                        }
                    }
                }
            }

            // Bottom Play All Bookmarks button
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 20
                visible: playlistBookmarksPopup.bookmarks.length > 0
                color: playAllBmM.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                Behavior on color { DColorAnim { duration: Style.shortDuration } }
                Row {
                    anchors.centerIn: parent; spacing: 6
                    DIcon { name: "play_arrow"; size: 18; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: "Play All Bookmarks"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: playAllBmM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const pl = playlistBookmarksPopup.targetPl;
                        playlistBookmarksPopup.close();
                        VideoService.playPlaylistBookmarks(pl);
                    }
                }
            }
        }
    }

    Popup {
        id: editBookmarkPopup
        anchors.centerIn: Overlay.overlay
        width: 380
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 20
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
        background: Rectangle { radius: Theme.cornerRadiusXL; color: Theme.surfaceContainerHigh; border.width: 1; border.color: Theme.outlineVariant }

        property string targetPath: ""
        property int indexInVideo: -1

        function openFor(bm) {
            if (!bm) return;
            targetPath = bm.path || "";
            indexInVideo = (typeof bm.indexInVideo === "number") ? bm.indexInVideo : -1;
            editBmNameIn.text = bm.name || "";
            editBmStartIn.text = VideoService.formatTimeMs(bm.startMs || 0);
            editBmEndIn.text = VideoService.formatTimeMs(bm.endMs || 0);
            open();
            editBmNameIn.forceActiveFocus();
        }

        function save() {
            const s = VideoService.parseTimeMs(editBmStartIn.text);
            const e = VideoService.parseTimeMs(editBmEndIn.text);
            if (s < 0 || e < 0) return;
            VideoService.updateBookmark(targetPath, indexInVideo, editBmNameIn.text, s, e);
            close();
        }

        contentItem: ColumnLayout {
            spacing: Theme.spacingM

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                DIcon { name: "edit"; size: 20; color: Theme.primary }
                StyledText { text: "Edit Bookmark Section"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Bold; color: Theme.surfaceText; Layout.fillWidth: true }
            }

            ColumnLayout {
                Layout.fillWidth: true; spacing: 4
                Row { spacing: 5; DIcon { name: "label"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Section Name"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36; radius: 18; color: Theme.surfaceContainerLow; border.width: 1; border.color: editBmNameIn.activeFocus ? Theme.primary : Theme.outlineVariant
                    TextInput { id: editBmNameIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; selectByMouse: true; onAccepted: editBookmarkPopup.save() }
                }
            }

            GridLayout {
                Layout.fillWidth: true; columns: 2; columnSpacing: Theme.spacingS; rowSpacing: 4
                Row { spacing: 5; DIcon { name: "schedule"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "Start (MM:SS:MS)"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                Row { spacing: 5; DIcon { name: "schedule"; size: 13; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter } StyledText { text: "End (MM:SS:MS)"; font.pixelSize: Theme.fontSizeSmall - 1; font.weight: Font.Medium; color: Theme.primary } }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36; radius: 18; color: Theme.surfaceContainerLow; border.width: 1; border.color: editBmStartIn.activeFocus ? Theme.primary : Theme.outlineVariant
                    TextInput { id: editBmStartIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; selectByMouse: true; onAccepted: editBookmarkPopup.save() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36; radius: 18; color: Theme.surfaceContainerLow; border.width: 1; border.color: editBmEndIn.activeFocus ? Theme.primary : Theme.outlineVariant
                    TextInput { id: editBmEndIn; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: TextInput.AlignVCenter; color: Theme.surfaceText; font.pixelSize: Theme.fontSizeSmall; selectByMouse: true; onAccepted: editBookmarkPopup.save() }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36
                    topLeftRadius: 18; bottomLeftRadius: 18
                    topRightRadius: ebmCanM.containsMouse ? 18 : 6; bottomRightRadius: ebmCanM.containsMouse ? 18 : 6
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: ebmCanM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerLow
                    border.width: 1; border.color: Theme.outlineVariant
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "close"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: ebmCanM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: editBookmarkPopup.close() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36
                    topLeftRadius: ebmSavM.containsMouse ? 18 : 6; bottomLeftRadius: ebmSavM.containsMouse ? 18 : 6
                    topRightRadius: 18; bottomRightRadius: 18
                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    color: ebmSavM.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        DIcon { name: "check"; size: 16; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Save"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: ebmSavM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: editBookmarkPopup.save() }
                }
            }
        }
    }
}
