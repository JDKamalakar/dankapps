pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

FocusScope {
    id: root

    property real topInset: 0
    property int selected: 0
    // While a game is played nothing of the library stays loaded.
    property bool asleep: false
    property bool isFullscreen: false
    property bool sidebarOpened: false
    property bool fullscreenBarOpen: false
    property bool profilePreviewOpen: false
    readonly property bool fullscreenDockShown: fullscreenDock.shown
    property string fullscreenViewMode: "carousel"
    onIsFullscreenChanged: {
        fullscreenBarOpen = false;
        if (isFullscreen)
            fullscreenViewMode = "carousel";
    }
    // The carousel needs room to show the games beside the chosen one; a narrow window shows the covers instead,
    // without changing the choice.
    readonly property bool carouselFits: width >= 720
    readonly property var views: allViews.filter(view => view.key !== "carousel" || carouselFits)
    readonly property var allViews: [
        {
            "key": "cover",
            "label": I18n.tr("Covers"),
            "icon": "grid_view"
        },
        {
            "key": "banner",
            "label": I18n.tr("Banners"),
            "icon": "view_agenda"
        },
        {
            "key": "icon",
            "label": I18n.tr("Icons"),
            "icon": "apps"
        },
        {
            "key": "list",
            "label": I18n.tr("List"),
            "icon": "view_list"
        },
        {
            "key": "carousel",
            "label": I18n.tr("Carousel"),
            "icon": "view_carousel"
        }
    ]
    readonly property string effectiveViewKey: isFullscreen ? fullscreenViewMode : SettingsData.viewMode
    readonly property var view: views.find(view => view.key === effectiveViewKey) ?? views[0]

    function setViewMode(key) {
        if (isFullscreen)
            fullscreenViewMode = key;
        else
            SettingsData.viewMode = key;
    }
    readonly property string artKind: grid.layout.kind
    property alias toolbar: toolbar
    property alias tabs: bar
    readonly property bool immersive: view.key === "carousel" && shown.length > 0
    readonly property var carouselGame: carousel.item?.game ?? null
    readonly property int hiddenCount: Games.games.filter(game => game.hidden).length
    readonly property var sorters: ({
            "name": (a, b) => a.name.localeCompare(b.name),
            "recent": (a, b) => (b.lastPlayed || 0) - (a.lastPlayed || 0) || a.name.localeCompare(b.name),
            "playtime": (a, b) => (b.playtime || 0) - (a.playtime || 0) || a.name.localeCompare(b.name),
            "added": (a, b) => b.added - a.added || a.name.localeCompare(b.name),
            "size": (a, b) => {
                const sa = a.sizeBytes || a.requiredSize || 0;
                const sb = b.sizeBytes || b.requiredSize || 0;
                if (sa === 0 && sb === 0) return a.name.localeCompare(b.name);
                if (sa === 0) return 1;
                if (sb === 0) return -1;
                return sb - sa || a.name.localeCompare(b.name);
            },
            "size_asc": (a, b) => {
                const sa = a.sizeBytes || a.requiredSize || 0;
                const sb = b.sizeBytes || b.requiredSize || 0;
                if (sa === 0 && sb === 0) return a.name.localeCompare(b.name);
                if (sa === 0) return 1;
                if (sb === 0) return -1;
                return sa - sb || a.name.localeCompare(b.name);
            },
            "rating": (a, b) => {
                const ra = a.rating || 0;
                const rb = b.rating || 0;
                if (ra === 0 && rb === 0) return a.name.localeCompare(b.name);
                if (ra === 0) return 1;
                if (rb === 0) return -1;
                return rb - ra || a.name.localeCompare(b.name);
            }
        })
    property string wantedPlatform: ""
    // The games of every tab but Hidden (and auto-hidden non-game entries when enabled).
    readonly property var here: Games.games.filter(game => !game.hidden && !(Games.autoHideNonGames && game.nonGame === true))
    // The tab: empty for every game, "favorites", "hidden", or a collection behind "in:". Falls back to every game when it has none left.
    property string wantedGroup: ""
    property bool _appliedDefaultGroup: false

    Component.onCompleted: {
        if (!_appliedDefaultGroup) {
            _appliedDefaultGroup = true;
            const def = root.isFullscreen ? SettingsData.defaultFilterFullscreen : SettingsData.defaultFilterDesktop;
            if (def)
                wantedGroup = def;
        }
    }
    readonly property bool showingHidden: group === "hidden"
    readonly property var groups: {
        const favorites = here.filter(game => game.favorite).length;
        const collections = Games.collections.map(name => ({
                    "key": "in:" + name,
                    "label": name,
                    "count": here.filter(game => Games.isIn(game, name)).length
                })).filter(entry => entry.count > 0);
        if (favorites === 0 && collections.length === 0 && hiddenCount === 0)
            return [];
        return [
            {
                "key": "",
                "label": I18n.tr("All"),
                "count": here.length
            },
            ...(favorites > 0 ? [
                {
                    "key": "favorites",
                    "label": I18n.tr("Favorites"),
                    "icon": "star",
                    "count": favorites
                }
            ] : []),
            ...collections,
            ...(hiddenCount > 0 ? [
                {
                    "key": "hidden",
                    "label": I18n.tr("Hidden"),
                    "icon": "visibility_off",
                    "count": hiddenCount
                }
            ] : []),
            ...(SettingsData.showHomeFilter ? [
                {
                    "key": "wrapped",
                    "label": I18n.tr("Home"),
                    "icon": "home",
                    "count": 0
                }
            ] : [])
        ];
    }

    property var _selectedByGroup: ({})
    property string _prevGroup: ""

    onGroupChanged: {
        if (group !== "wrapped" && wrappedOverlay.opened)
            wrappedOverlay.close();
        if (group === "wrapped") {
            Qt.callLater(() => {
                if (root.group === "wrapped")
                    homePage.forceActiveFocus(Qt.TabFocusReason);
            });
        }
        // Save last index for previous group before switching.
        const map = Object.assign({}, _selectedByGroup);
        map[_prevGroup] = Math.max(0, selected);
        _selectedByGroup = map;
        _prevGroup = group;

        // Restore last index for the new group (or 0 — start of the filter).
        const saved = map[group] ?? 0;
        const maxIdx = Math.max(0, shown.length - 1);
        const target = Math.max(0, Math.min(saved, maxIdx));
        selected = target;
        grid.currentIndex = target;
        Qt.callLater(() => {
            const safeMax = Math.max(0, root.shown.length - 1);
            const finalIdx = Math.max(0, Math.min(target, safeMax));
            root.selected = finalIdx;
            if (!root.immersive)
                grid.currentIndex = finalIdx;
            carousel.item?.select(finalIdx);
        });
    }

    function inGroup(game, group) {
        switch (group) {
        case "":
            return true;
        case "favorites":
            return game.favorite === true;
        case "installed":
            return !game.gone;
        }
        if (group.startsWith("store:")) {
            const store = group.slice(6);
            return typeof game.launcher === "string" && game.launcher.toLowerCase().startsWith(store + ":");
        }
        return Games.isIn(game, group.slice(3));
    }

    function followRename(from, to) {
        if (wantedGroup === "in:" + from)
            wantedGroup = "in:" + (Games.collections.find(name => name.toLowerCase() === to.toLowerCase()) ?? to);
    }

    readonly property var grouped: showingHidden ? Games.games.filter(game => game.hidden) : here.filter(game => inGroup(game, group))
    readonly property bool hasBothPlatforms: {
        const here = grouped;
        return here.some(game => Games.isWindows(game)) && here.some(game => !Games.isWindows(game));
    }
    readonly property string platform: hasBothPlatforms ? wantedPlatform : ""
    readonly property var searched: platform === "" ? grouped : grouped.filter(game => Games.isWindows(game) === (platform === "windows"))
    readonly property var shown: {
        const words = toolbar.searchText.trim().toLowerCase().split(/\s+/);
        return searched.filter(game => words.every(word => game.name.toLowerCase().includes(word))).sort(sorters[SettingsData.sortBy] ?? sorters.name);
    }

    // The chosen game shown in the right split-view detail pane (windowed mode only; fullscreen/carousel opens GamePage).
    property bool detailsHidden: false
    readonly property var detailed: (immersive || isFullscreen || detailsHidden || Gamepad.inUse) ? null : (shown[selected] ?? null)
    readonly property bool splitDetailVisible: !immersive && !isFullscreen && !asleep && SettingsData.detailViewMode !== "fullscreen" && detailed !== null
    readonly property real barRoom: 0

    readonly property bool onHomeWanted: wantedGroup === "wrapped" && SettingsData.showHomeFilter
    readonly property bool sidebarEnabled: root.view.key !== "carousel" && !root.isFullscreen && !root.asleep && (root.width >= 560 || SettingsData.sidebarFloating || root.onHomeWanted)
    readonly property bool floatingSidebarOnHome: root.onHomeWanted && !root.isFullscreen && root.view.key !== "carousel"
    readonly property bool effectiveFloatingSidebar: SettingsData.sidebarFloating || root.floatingSidebarOnHome
    readonly property var storeMetaList: [
        { "id": "steam", "text": "Steam", "icon": "sports_esports" },
        { "id": "epic", "text": "Epic", "icon": "bolt" },
        { "id": "gog", "text": "GOG", "icon": "videogame_asset" },
        { "id": "amazon", "text": "Amazon", "icon": "redeem" },
        { "id": "ubisoft", "text": "Ubisoft", "icon": "shield" },
        { "id": "ea", "text": "EA", "icon": "sports" },
        { "id": "battlenet", "text": "Battle.net", "icon": "sports_esports" },
        { "id": "psn", "text": "PlayStation", "icon": "sports_esports" },
        { "id": "itchio", "text": "itch.io", "icon": "extension" },
        { "id": "zoom", "text": "ZOOM", "icon": "album" },
        { "id": "humble", "text": "Humble", "icon": "inventory_2" },
        { "id": "lutris", "text": "Lutris", "icon": "extension" },
        { "id": "heroic", "text": "Heroic", "icon": "shield" }
    ]
    readonly property var storeCounts: {
        const counts = {};
        for (let i = 0; i < here.length; i++) {
            const l = here[i].launcher;
            if (typeof l === "string" && l.length > 0) {
                const colon = l.indexOf(":");
                if (colon > 0) {
                    const key = l.slice(0, colon).toLowerCase();
                    counts[key] = (counts[key] || 0) + 1;
                }
            }
        }
        return counts;
    }
    readonly property var storeSvgMap: ({
        "all": "all.png",
        "installed": "installed.png",
        "favorites": "favorite.png",
        "steam": "steam.png",
        "epic": "epic.png",
        "gog": "gog.png",
        "amazon": "amazon.png",
        "ubisoft": "ubisoft.png",
        "ea": "ea.png",
        "itchio": "itchio.png",
        "humble": "humble.png",
        "battlenet": "battlenet.png",
        "rockstar": "rockstar.png",
        "psn": "playstation.png",
        "playstation": "playstation.png"
    })
    readonly property var storeActiveSvgMap: ({
        "gog": "gog_filled.png",
        "windows": "windows_filled.png",
        "steam": "steam_filled.png",
        "ea": "ea_filled.png",
        "battlenet": "battlenet_filled.png",
        "psn": "playstation.png",
        "playstation": "playstation.png"
    })
    function storeIconUrl(storeId) {
        const file = storeSvgMap[storeId] ?? "";
        return file ? Qt.resolvedUrl("../../Assets/logos/" + file).toString() : "";
    }
    function storeActiveIconUrl(storeId) {
        const file = storeActiveSvgMap[storeId] ?? storeSvgMap[storeId] ?? "";
        return file ? Qt.resolvedUrl("../../Assets/logos/" + file).toString() : "";
    }
    function sortByFilterOrder(items) {
        const hidden = Array.from(SettingsData.hiddenFilters || []);
        const visible = hidden.length > 0 ? items.filter(it => !hidden.includes(it.key)) : items;
        const order = Array.from(SettingsData.filterOrder || []);
        if (order.length === 0)
            return visible;
        const idxMap = {};
        for (let i = 0; i < order.length; i++)
            idxMap[order[i]] = i;
        return visible.slice().sort((a, b) => {
            const ia = idxMap[a.key] !== undefined ? idxMap[a.key] : 9999;
            const ib = idxMap[b.key] !== undefined ? idxMap[b.key] : 9999;
            return ia - ib;
        });
    }

    readonly property var sidebarItems: {
        if (root.isFullscreen || root.view.key === "carousel")
            return [];
        const favorites = here.filter(game => game.favorite).length;
        const installedCount = here.filter(game => !game.gone).length;
        const collections = SettingsData.showCollectionFilters
            ? Games.collections.map(name => ({
                    "key": "in:" + name,
                    "text": name,
                    "icon": SettingsData.collectionIcon(name),
                    "badgeCount": here.filter(game => Games.isIn(game, name)).length
                })).filter(entry => entry.badgeCount > 0)
            : [];
        const storeEntries = SettingsData.showPlatformFilters
            ? storeMetaList.map(st => ({
                    "key": "store:" + st.id,
                    "text": st.text,
                    "icon": st.icon,
                    "iconUrl": storeIconUrl(st.id),
                    "activeIconUrl": storeActiveIconUrl(st.id),
                    "badgeCount": storeCounts[st.id] || 0
                })).filter(e => e.badgeCount > 0)
            : [];
        return sortByFilterOrder([
            ...(SettingsData.showHomeFilter ? [
                {
                    "key": "wrapped",
                    "text": I18n.tr("Home"),
                    "icon": "home",
                    "badgeCount": 0
                }
            ] : []),
            {
                "key": "",
                "text": I18n.tr("All Games"),
                "icon": "sports_esports",
                "iconUrl": storeIconUrl("all"),
                "badgeCount": here.length
            },
            ...(SettingsData.showInstalledFilter ? [
                {
                    "key": "installed",
                    "text": I18n.tr("Installed"),
                    "icon": "download_done",
                    "iconUrl": storeIconUrl("installed"),
                    "badgeCount": installedCount
                }
            ] : []),
            ...(favorites > 0 ? [
                {
                    "key": "favorites",
                    "text": I18n.tr("Favorites"),
                    "icon": "favorite",
                    "iconUrl": storeIconUrl("favorites"),
                    "badgeCount": favorites
                }
            ] : []),
            ...storeEntries,
            ...collections,
            ...(hiddenCount > 0 ? [
                {
                    "key": "hidden",
                    "text": I18n.tr("Hidden"),
                    "icon": "visibility_off",
                    "badgeCount": hiddenCount
                }
            ] : [])
        ]);
    }
    readonly property string group: (groups.some(entry => entry.key === wantedGroup) || sidebarItems.some(entry => entry.key === wantedGroup) || fullscreenFilterItems.some(entry => entry.key === wantedGroup)) ? wantedGroup : ""

    signal gameOpened(string id)
    signal storesRequested
    signal settingsRequested
    signal runnersRequested
    signal fullscreenToggleRequested
    signal addRequested(string platform)
    signal importRequested
    signal installRequested
    signal appMenuRequested
    signal editRequested(var game)
    signal envEditRequested(var game)
    signal artworkRequested(var game)
    signal removeRequested(var game)
    signal markNonGameRequested(var game)
    signal componentsRequested(var game)
    signal collectionRequested(var game)
    signal savesRequested(var game)
    signal prefixDeletionRequested(var game)
    signal renameRequested(string collection)
    signal deleteRequested(string collection)

    function syncCard(id) {
        if (immersive || !id)
            return;
        const idx = shown.findIndex(game => game.id === id);
        if (idx < 0)
            return;
        selected = idx;
        grid.currentIndex = idx;
        grid.keepClear();
    }

    // Where a game's artwork is on screen, for the page that grows out of it. Null when it is not.
    function artworkRect(id) {
        if (immersive)
            return null;
        const idx = shown.findIndex(game => game.id === id);
        if (idx < 0)
            return null;
        const tile = grid.itemAtIndex(idx);
        const cover = tile?.coverItem;
        if (!tile || !cover)
            return null;
        const at = grid.contentItem.mapToItem(root, tile.x + cover.x, tile.y + cover.y);
        return at.y + cover.height > grid.y && at.y < height ? Qt.rect(at.x, at.y, cover.width, cover.height) : null;
    }

    Connections {
        target: Games

        function onLoadedChanged() {
            const index = root.shown.findIndex(game => game.id === Games.selected);
            if (index < 1)
                return;
            root.selected = index;
            Qt.callLater(() => {
                if (carousel.item) {
                    carousel.item.select(index);
                    return;
                }
                grid.currentIndex = index;
                grid.revealIndex(index);
            });
        }
    }

    function open(id) {
        const index = shown.findIndex(game => game.id === id);
        if (index >= 0) {
            selected = index;
            if (!immersive)
                grid.currentIndex = index;
        }
        if (Gamepad.inUse || immersive || isFullscreen || SettingsData.detailViewMode === "fullscreen") {
            gameOpened(id);
            return;
        }
        detailsHidden = false;
        grid.forceActiveFocus();
    }

    function play(game) {
        if (!Games.isRunning(game.id))
            Games.launch(game);
    }

    // F9 shows or hides the details of the chosen game.
    function toggleDetails() {
        if (immersive)
            return;
        if (SettingsData.detailViewMode === "fullscreen") {
            const game = shown[grid.currentIndex];
            if (game)
                gameOpened(game.id);
            return;
        }
        detailsHidden = !detailsHidden;
        grid.forceActiveFocus();
    }

    // F2 edits the chosen game and Delete removes it.
    function handleGameKey(event) {
        const game = shown[grid.currentIndex];
        switch (event.key) {
        case Qt.Key_F2:
            if (game)
                editRequested(game);
            return !!game;
        case Qt.Key_Delete:
            if (game && !Games.isRunning(game.id))
                removeRequested(game);
            return !!game;
        }
        return false;
    }

    function showMenu(game, art) {
        const at = art.mapToItem(root, 0, 0);
        gameMenu.get().showBeside(game, Qt.rect(at.x, at.y, art.width, art.height));
    }

    function openMenu() {
        if (carousel.item) {
            carousel.item.openMenu();
            return;
        }
        const tile = grid.currentItem;
        if (tile?.game)
            showMenu(tile.game, grid.listed ? tile : tile.coverItem);
    }

    // Bigger or smaller artwork, a column at a time and as far as the setting goes.
    // Sizes go in the same steps as the slider in the settings. In the grid a step makes room for a column more or
    // less, so each one shows.
    function resize(delta) {
        const step = Theme.coverWidthStep;
        const snap = width => Math.max(Theme.coverWidthMin, Math.min(Theme.coverWidthMax, Theme.coverWidthMin + Math.round((width - Theme.coverWidthMin) / step) * step));
        const current = snap(SettingsData.coverWidth);
        let width = current + delta * step;
        if (!immersive) {
            if (grid.listed)
                return;
            const columns = Math.max(1, grid.columns - delta);
            width = snap((grid.width / (columns + 0.5) - Theme.spacingL) / grid.layout.scale);
            if (width === current)
                width = current + delta * step;
        }
        zooming.restart();
        SettingsData.set("coverWidth", snap(width));
    }

    // The tiles grow and shrink only while the size is being changed, not while the window is resized.
    Timer {
        id: zooming
        interval: Theme.expressiveDurations.expressiveDefaultSpatial
    }

    Keys.onPressed: event => {
        if (toolbar.searchFocused())
            return;
        if (grid.activeFocus && !immersive && handleGameKey(event)) {
            event.accepted = true;
            return;
        }
        // Typing anywhere in the library searches it.
        if (event.text.trim() !== "" && !/[\x00-\x1f\x7f]/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            toolbar.focusSearch();
            toolbar.searchText += event.text;
            event.accepted = true;
            return;
        }
        if (event.key !== Qt.Key_Menu && !(event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier))
            return;
        openMenu();
        event.accepted = true;
    }

    OnDemand {
        id: gameMenu

        sourceComponent: GameMenu {
            parent: root
            shownId: root.detailed?.id ?? ""
            onOpenRequested: id => root.open(id)
            onEditRequested: game => root.editRequested(game)
            onEnvEditRequested: game => root.envEditRequested(game)
            onArtworkRequested: game => root.artworkRequested(game)
            onRemoveRequested: game => root.removeRequested(game)
            onMarkNonGameRequested: game => root.markNonGameRequested(game)
            onComponentsRequested: game => root.componentsRequested(game)
            onCollectionRequested: game => root.collectionRequested(game)
            onSavesRequested: game => root.savesRequested(game)
            onPrefixDeletionRequested: game => root.prefixDeletionRequested(game)
        }
    }

    // Within the page only, so a view that changes behind a dialog, settings or a search leaves them the keyboard.
    function preferView() {
        if (!toolbar.searchFocused() && !bar.activeFocus)
            (immersive ? carousel : grid).focus = true;
    }

    // True when there was a search to end.
    function endSearch() {
        if (toolbar.searchText === "" && !toolbar.searchFocused())
            return false;
        toolbar.searchText = "";
        focusGrid();
        return true;
    }

    // A key from the keyboard rather than the gamepad means it, not the gamepad, is in use now.
    function keyPressed() {
        Gamepad.keysUsed = true;
        if (!Gamepad.sending)
            Gamepad.inUse = false;
    }

    function focusAbove() {
        if (bar.visible)
            bar.forceActiveFocus(Qt.TabFocusReason);
        else
            toolbar.focusSearch();
    }

    // False when there are no collections to go through.
    function turnGroup(delta) {
        if (groups.length === 0)
            return false;
        const at = groups.findIndex(entry => entry.key === group);
        wantedGroup = groups[(at + delta + groups.length) % groups.length].key;
        return true;
    }

    Timer {
        id: dockPeekTimer
        interval: 1800
        onTriggered: {
            if (!fullscreenDock.activeFocus)
                root.fullscreenBarOpen = false;
        }
    }

    function turnFilter(delta) {
        const items = fullscreenFilterItems;
        if (!items || items.length <= 1)
            return turnGroup(delta);
        const at = items.findIndex(entry => entry.key === group);
        const nextIdx = ((at < 0 ? 0 : at) + delta + items.length) % items.length;
        if ((root.isFullscreen || root.view.key === "carousel") && root.canShowFullscreenBar) {
            root.fullscreenBarOpen = true;
            dockPeekTimer.restart();
        }
        wantedGroup = items[nextIdx].key;
        fullscreenDock.dockIndex = nextIdx;
        SoundService.playNav();
        return true;
    }

    function turnView(delta) {
        setViewMode(views[(views.indexOf(view) + delta + views.length) % views.length].key);
    }

    function focusGrid() {
        if (root.group === "wrapped") {
            homePage.keyed = true;
            homePage.forceActiveFocus(Qt.TabFocusReason);
            return;
        }
        if (importButton.visible) {
            importButton.forceActiveFocus(Qt.TabFocusReason);
            return;
        }
        (carousel.item ?? grid).forceActiveFocus();
    }

    readonly property bool filtersEnabled: SettingsData.showInstalledFilter || SettingsData.showPlatformFilters || SettingsData.showCollectionFilters
    readonly property var fullscreenFilterItems: {
        if (!(root.isFullscreen || root.view.key === "carousel") || !filtersEnabled)
            return [];
        const items = [{ "key": "", "text": I18n.tr("All Games"), "icon": "sports_esports", "svg": root.storeIconUrl("all") }];
        if (SettingsData.showInstalledFilter)
            items.push({ "key": "installed", "text": I18n.tr("Installed"), "icon": "download_done", "svg": root.storeIconUrl("installed") });
        if (here.some(g => g.favorite))
            items.push({ "key": "favorites", "text": I18n.tr("Favorites"), "icon": "favorite", "svg": root.storeIconUrl("favorites") });
        if (SettingsData.showCollectionFilters) {
            for (const name of Games.collections) {
                if (here.some(g => Games.isIn(g, name)))
                    items.push({ "key": "in:" + name, "text": name, "icon": SettingsData.collectionIcon(name), "svg": "" });
            }
        }
        if (SettingsData.showPlatformFilters) {
            for (const st of storeMetaList) {
                if ((storeCounts[st.id] || 0) > 0) {
                    items.push({
                        "key": "store:" + st.id,
                        "text": st.text,
                        "icon": st.icon,
                        "svg": root.storeIconUrl(st.id),
                        "activeSvg": root.storeActiveIconUrl(st.id)
                    });
                }
            }
        }
        if (hiddenCount > 0)
            items.push({ "key": "hidden", "text": I18n.tr("Hidden"), "icon": "visibility_off", "svg": "" });
        if (SettingsData.showHomeFilter)
            items.push({ "key": "wrapped", "text": I18n.tr("Home"), "icon": "home", "svg": "" });
        return items.length > 1 ? sortByFilterOrder(items) : [];
    }
    readonly property bool canShowFullscreenBar: (root.isFullscreen || root.view.key === "carousel") && root.fullscreenFilterItems.length > 1

    Loader {
        id: carousel

        anchors.fill: parent
        active: root.view.key === "carousel" && !root.asleep
        visible: root.immersive && !root.asleep
        onLoaded: root.preferView()
        sourceComponent: CarouselView {
            topInset: bar.y + bar.height
            bottomInset: fullscreenDock.shown ? fullscreenDock.height : 0
            games: root.shown
            menuGameId: gameMenu.item?.opened ? gameMenu.item.gameId : ""
            filterKey: root.group + "|" + SettingsData.sortBy
            startIndex: root.selected
            onAppMenuRequested: root.appMenuRequested()
            onSelected: index => {
                root.selected = Math.max(0, index);
                const map = Object.assign({}, root._selectedByGroup);
                map[root.group] = root.selected;
                root._selectedByGroup = map;
                SoundService.playNav();
                if ((root.isFullscreen || root.immersive) && root.shown[root.selected])
                    SoundService.scheduleCarouselTune(root.shown[root.selected]);
            }
            onOpened: id => {
                root.gameOpened(id);
            }
            onSearchRequested: {
                SoundService.playNav();
                root.focusAbove();
            }
            onBottomBarRequested: {
                if (root.canShowFullscreenBar) {
                    SoundService.playNav();
                    root.fullscreenBarOpen = true;
                    fullscreenDock.forceActiveFocus();
                }
            }
            onKeyPressed: root.keyPressed()
            onMenuRequested: (game, card) => root.showMenu(game, card)
        }
    }

    LibraryToolbar {
        id: toolbar
        onHome: root.group === "wrapped"
        z: 20

        anchors.top: parent.top
        anchors.topMargin: Math.max(root.topInset, (root.isFullscreen || root.view.key === "carousel") ? Theme.spacingM : 0)
        anchors.left: (sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.right : parent.left
        anchors.right: parent.right
        anchors.leftMargin: (sidebar.visible && root.effectiveFloatingSidebar) ? Theme.spacingL + Theme.spacingS : Theme.spacingL
        anchors.rightMargin: detailPane.occupiedWidth > 0 ? detailPane.occupiedWidth + Theme.spacingS : Theme.spacingL
        views: root.views
        view: root.view
        onViewChosen: key => root.setViewMode(key)
        onAppMenuRequested: root.appMenuRequested()
        gameCount: root.searched.length
        isFullscreen: root.isFullscreen
        carouselMode: root.view.key === "carousel"
        sidebarOpened: root.sidebarOpened
        profilePreview: root.profilePreviewOpen
        canShowDetails: !root.immersive && !Gamepad.inUse && SettingsData.detailViewMode !== "fullscreen"
        detailsShown: root.splitDetailVisible
        onDetailsToggled: root.toggleDetails()
        onLeaveRequested: bar.visible && Gamepad.sending ? root.focusAbove() : root.focusGrid()
        onSearchEnded: root.endSearch()
        onSearchAccepted: {
            if (root.shown.length > 0)
                root.open(root.shown[0].id);
        }
        onImportRequested: root.importRequested()
        onInstallRequested: root.installRequested()
        onAddRequested: platform => root.addRequested(platform)
        platform: root.platform
        canChoosePlatform: root.hasBothPlatforms
        onPlatformChosen: platform => {
            root.wantedPlatform = platform;
            root.focusGrid();
        }
    }

    CollectionBar {
        id: bar

        anchors.top: toolbar.bottom
        anchors.topMargin: visible ? Theme.spacingS : 0
        anchors.left: toolbar.left
        anchors.right: toolbar.right
        height: visible ? implicitHeight : 0
        visible: root.groups.length > 0 && !sidebar.visible && !root.isFullscreen && root.view.key !== "carousel"
        entries: root.groups
        current: root.group
        overArtwork: root.immersive
        onChosen: key => {
            if (wrappedOverlay.opened)
                wrappedOverlay.close();
            root.wantedGroup = key;
        }
        onUpRequested: toolbar.focusSearch()
        onDownRequested: root.focusGrid()
        onRenameRequested: collection => root.renameRequested(collection)
        onDeleteRequested: collection => root.deleteRequested(collection)
    }

    DGridView {
        id: grid

        // The carousel shows the games itself.
        readonly property bool used: !root.asleep && root.view.key !== "carousel"
        readonly property var layout: {
            switch (root.view.key) {
            case "banner":
                return {
                    "kind": "hero",
                    "scale": 2.2,
                    "ratio": 0.46
                };
            case "icon":
                return {
                    "kind": "icon",
                    "scale": 0.65,
                    "ratio": 1
                };
            case "list":
                return {
                    "kind": "list",
                    "scale": 1,
                    "ratio": 1
                };
            default:
                return {
                    "kind": "grid",
                    "scale": 1,
                    "ratio": 1.5
                };
            }
        }
        readonly property bool listed: layout.kind === "list"
        readonly property int columns: listed ? 1 : Math.max(layout.scale > 1 ? 1 : 2, Math.floor(width / (SettingsData.coverWidth * layout.scale + Theme.spacingL)))
        // The columns after the name in the list, which a narrow window or split detail leaves out.
        readonly property bool wideList: !root.splitDetailVisible && width > 640
        readonly property real listColumn: Math.round(Math.max(110, Math.min(170, width * 0.14)))

        anchors.top: bar.bottom
        anchors.topMargin: Theme.spacingS
        anchors.left: (sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.right : parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: (sidebar.visible && root.effectiveFloatingSidebar) ? Theme.spacingM : Theme.spacingS
        anchors.rightMargin: root.splitDetailVisible ? detailPane.targetWidth + Theme.spacingS * 2 : Theme.spacingS
        // A lifted cover and its ring reach past the cell, so the first row and the side columns get room.
        readonly property real across: width / columns
        readonly property real grown: (Theme.coverLift - 1) / 2
        readonly property real reach: Theme.currentRingRoom * Theme.coverLift + grown * across
        // Room above the first row and below the last, kept as a header and a footer, which the wheel scrolls to,
        // rather than as margins, which it does not.
        readonly property real roomAbove: listed ? 0 : Math.max(0, Math.ceil(Theme.currentRingRoom * Theme.coverLift + grown * across * layout.ratio - Theme.spacingS))
        readonly property real roomBelow: Gamepad.hintsHeight + root.barRoom
        leftMargin: listed ? 0 : Math.max(0, Math.ceil(reach - Theme.spacingL / 2))
        rightMargin: leftMargin
        visible: !root.immersive && !root.asleep

        Behavior on cellWidth {
            enabled: Theme.animationsEnabled && zooming.running
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveDefaultSpatial
                easing.type: Easing.OutCubic
            }
        }

        Behavior on cellHeight {
            enabled: Theme.animationsEnabled && zooming.running
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveDefaultSpatial
                easing.type: Easing.OutCubic
            }
        }

        focus: true
        activeFocusOnTab: true
        clip: true
        onCurrentIndexChanged: {
            if (used && currentIndex >= 0)
                root.selected = currentIndex;
            Qt.callLater(keepClear);
        }

        // The view runs on under the hint bar, so the current game is kept above it with room for its ring.
        function keepClear() {
            const item = currentItem;
            if (!item)
                return;
            const top = item.y - Math.max(Theme.currentRingRoom, roomAbove);
            const bottom = item.y + item.height + Theme.currentRingRoom;
            const shown = height - Gamepad.hintsHeight - root.barRoom;
            let y = contentY;
            if (bottom > y + shown)
                y = bottom - shown;
            if (top < y + revealInsetTop)
                y = top - revealInsetTop;
            contentY = Math.max(originY - topMargin, Math.min(originY + contentHeight + bottomMargin - height, y));
        }
        onVisibleChanged: {
            if (!visible)
                return;
            root.preferView();
            const wanted = root.selected;
            Qt.callLater(() => {
                currentIndex = wanted;
                revealIndex(wanted);
            });
        }
        keyNavigationEnabled: true
        cellWidth: Math.floor((width - leftMargin - rightMargin) / columns)
        cellHeight: listed ? Theme.listItemHeight : (layout.kind === "hero" ? Math.round((cellWidth - Theme.spacingL) * layout.ratio) + Theme.spacingL : Math.round((cellWidth - Theme.spacingL) * layout.ratio) + Theme.spacingL * 2 + Theme.fontSizeMedium * 2)
        model: ScriptModel {
            values: grid.used ? root.shown : []
            objectProp: "id"
        }

        Keys.onPressed: event => {
            root.keyPressed();
            event.accepted = false;
        }

        Keys.onUpPressed: event => {
            root.keyPressed();
            event.accepted = currentIndex < columns;
            if (event.accepted && Gamepad.sending)
                root.focusAbove();
        }

        // Once the bar shows the game, Return plays it; else it shows it.
        Keys.onReturnPressed: {
            if (currentIndex < 0 || currentIndex >= root.shown.length)
                return;
            if (root.detailed?.id === root.shown[currentIndex].id && !Gamepad.inUse)
                root.play(root.shown[currentIndex]);
            else
                root.open(root.shown[currentIndex].id);
        }

        header: listed ? listHeader : coverRoom
        footer: Item {
            width: grid.width
            height: grid.roomBelow
        }

        Component {
            id: coverRoom

            Item {
                width: grid.width
                height: grid.roomAbove
            }
        }
        delegate: listed ? gameRow : gameTile

        Component {
            id: gameTile

            GameTile {
                id: tile

                required property var modelData
                required property int index

                property real _lastX: 0
                property real _lastY: 0
                property bool _hasPos: false

                transform: Translate {
                    id: slideShift
                    x: 0
                    y: 0
                }

                NumberAnimation {
                    id: animShiftX
                    target: slideShift
                    property: "x"
                    to: 0
                    duration: 260
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    id: animShiftY
                    target: slideShift
                    property: "y"
                    to: 0
                    duration: 260
                    easing.type: Easing.OutCubic
                }

                function _shiftFrom(dx, dy) {
                    if (!Theme.animationsEnabled || grid.moving || grid.flicking)
                        return;
                    if (Math.abs(dx) > 4 && Math.abs(dx) < grid.width) {
                        animShiftX.stop();
                        slideShift.x = dx;
                        animShiftX.start();
                    }
                    if (Math.abs(dy) > 4 && Math.abs(dy) < grid.height) {
                        animShiftY.stop();
                        slideShift.y = dy;
                        animShiftY.start();
                    }
                }

                Component.onCompleted: {
                    _lastX = x;
                    _lastY = y;
                    _hasPos = true;
                }

                onXChanged: {
                    if (_hasPos)
                        _shiftFrom(_lastX - x, 0);
                    _lastX = x;
                }

                onYChanged: {
                    if (_hasPos)
                        _shiftFrom(0, _lastY - y);
                    _lastY = y;
                }

                width: grid.cellWidth
                height: grid.cellHeight
                game: Games.find(modelData.id) ?? modelData
                kind: grid.layout.kind
                ratio: grid.layout.ratio
                current: grid.activeFocus && grid.currentIndex === index
                chosen: root.detailed?.id === game.id
                onOpened: {
                    grid.currentIndex = tile.index;
                    root.open(tile.game.id);
                }
                onPlayed: root.play(tile.game)
                onMenuRequested: () => {
                    root.focusGrid();
                    grid.currentIndex = tile.index;
                    root.showMenu(tile.game, tile.coverItem);
                }
            }
        }

        Component {
            id: gameRow

            GameRow {
                id: row

                required property var modelData
                required property int index

                width: grid.cellWidth
                height: grid.cellHeight
                game: Games.find(modelData.id) ?? modelData
                columnWidth: grid.listColumn
                wide: grid.wideList
                current: grid.activeFocus && grid.currentIndex === index
                chosen: root.detailed?.id === game.id
                onOpened: {
                    grid.currentIndex = row.index;
                    root.open(row.game.id);
                }
                onPlayed: root.play(row.game)
                onMenuRequested: () => {
                    root.focusGrid();
                    grid.currentIndex = row.index;
                    root.showMenu(row.game, row);
                }
            }
        }

        // Each heading sorts by its column.
        Component {
            id: listHeader

            Item {
                width: grid.width
                height: Theme.buttonHeightS + Theme.spacingS

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.iconButtonSize + Theme.spacingM + Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: grid.wideList ? [[I18n.tr("From"), ""], [I18n.tr("Playtime"), "playtime"], [I18n.tr("Last played"), "recent"]] : [[I18n.tr("Playtime"), "playtime"]]

                        SortHeading {
                            required property var modelData

                            width: grid.listColumn
                            text: modelData[0]
                            sortKey: modelData[1]
                        }
                    }
                }

                SortHeading {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingM + Theme.iconSizeLarge + Theme.spacingS + Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    width: implicitWidth
                    text: I18n.tr("Name")
                    sortKey: "name"
                }
            }
        }
    }

    // With no games yet, the ways to bring some in. Importing finds those of Steam, Lutris, Heroic and folders.
    Column {
        readonly property bool welcoming: !toolbar.searchText && Games.games.length === 0

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: (sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.width / 2 : 0
        width: Math.min(parent.width - ((sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.width : 0) - Theme.spacingXL * 2, 520)
        spacing: Theme.spacingM
        visible: Games.loaded && root.shown.length === 0 && root.group !== "wrapped"

        DIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: toolbar.searchText ? "search_off" : "stadia_controller"
            size: 56
            color: parent.welcoming ? Theme.primary : Theme.surfaceVariantText
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: toolbar.searchText ? I18n.tr("No game matches \"%1\"").arg(toolbar.searchText) : parent.welcoming ? I18n.tr("Welcome to DUX Game Hub") : I18n.tr("No games here")
            font.pixelSize: Theme.fontSizeXLarge
            font.weight: Theme.fontWeightMedium
            wrapMode: Text.Wrap
        }

        StyledText {
            width: parent.width
            visible: !toolbar.searchText || root.group !== ""
            horizontalAlignment: Text.AlignHCenter
            text: toolbar.searchText ? I18n.tr("No matches in this filter. Search in All Games to find it.") : I18n.tr("Bring in your games from Steam, Lutris, Heroic or a folder.")
            color: Theme.surfaceVariantText
            wrapMode: Text.Wrap
        }

        Item {
            width: 1
            height: Theme.spacingS
        }

        DButton {
            id: searchAllButton

            anchors.horizontalCenter: parent.horizontalCenter
            visible: toolbar.searchText !== "" && root.group !== ""
            Keys.onUpPressed: event => {
                event.accepted = Gamepad.sending;
                if (event.accepted)
                    toolbar.focusSearch();
            }
            text: Gamepad.hinting ? I18n.tr("Search in All Games (A)") : I18n.tr("Search in All Games")
            iconName: "search"
            onClicked: {
                root.wantedGroup = "";
                root.focusGrid();
            }
        }

        DButton {
            id: importButton

            anchors.horizontalCenter: parent.horizontalCenter
            visible: !toolbar.searchText
            Keys.onUpPressed: event => {
                event.accepted = Gamepad.sending;
                if (event.accepted)
                    toolbar.focusSearch();
            }
            onVisibleChanged: {
                if (visible && grid.activeFocus)
                    forceActiveFocus();
            }
            text: I18n.tr("Import games")
            iconName: "create_new_folder"
            onClicked: root.importRequested()
        }

        StyledText {
            width: parent.width
            visible: parent.welcoming
            horizontalAlignment: Text.AlignHCenter
            topPadding: Theme.spacingM
            text: I18n.tr("Or add one yourself")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: parent.welcoming
            spacing: Theme.spacingS

            DButton {
                variant: "tonal"
                text: I18n.tr("Linux game")
                iconName: "add"
                onClicked: root.addRequested("")
            }

            DButton {
                variant: "tonal"
                text: I18n.tr("Windows game")
                iconName: "add"
                onClicked: root.addRequested("windows")
            }

            DButton {
                variant: "tonal"
                text: I18n.tr("Game installer")
                iconName: "install_desktop"
                onClicked: root.installRequested()
            }
        }
    }

    DetailSplitPane {
        id: detailPane

        readonly property real availableWidth: Math.max(400, root.width - ((sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.width : 0) - Theme.spacingS * 3)
        // SS1: List view gets a comfortable left game list (~320-440px), with details filling the rest.
        // SS2: Covers/Banners/Icons split roughly 50/50 between grid and details panel.
        readonly property real targetWidth: grid.listed
            ? Math.max(420, availableWidth - Math.min(440, Math.max(320, availableWidth * 0.30)))
            : Math.max(380, Math.round(availableWidth * 0.50))
        property real slideProgress: root.splitDetailVisible ? 1 : 0
        readonly property real occupiedWidth: slideProgress * (targetWidth + Theme.spacingS)

        Behavior on slideProgress {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        anchors.top: parent.top
        anchors.topMargin: Math.max(root.topInset, root.isFullscreen ? Theme.spacingM : 0) + Theme.spacingS
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS - (1 - slideProgress) * (targetWidth + Theme.spacingS)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spacingS + Gamepad.bottomInset
        width: targetWidth
        opacity: slideProgress
        visible: slideProgress > 0.001
        game: root.detailed
        onCloseRequested: root.detailsHidden = true
        onEditRequested: game => root.editRequested(game)
        onSavesRequested: game => root.savesRequested(game)
        onFullDetailsRequested: id => root.gameOpened(id)
        onMenuRequested: (game, from) => root.showMenu(game, from)
    }

    // Floating sidebar outside click catcher
    MouseArea {
        anchors.fill: parent
        z: 45
        visible: sidebar.visible && root.effectiveFloatingSidebar && sidebar._floatingRevealed
        onPressed: mouse => {
            sidebar._floatingRevealed = false;
            mouse.accepted = false;
        }
    }

    // Unified DUX left sidebar rail (supports beside / below / icons_only, floating & centered)
    Item {
        id: sidebar

        property bool _floatingRevealed: !root.floatingSidebarOnHome
        readonly property bool _isHidden: root.effectiveFloatingSidebar && !_floatingRevealed

        Connections {
            target: root
            function onFloatingSidebarOnHomeChanged() {
                if (root.floatingSidebarOnHome) {
                    sidebarHideTimer.stop();
                    sidebar._floatingRevealed = false;
                } else if (!SettingsData.sidebarFloating) {
                    sidebarHideTimer.stop();
                    sidebar._floatingRevealed = true;
                }
            }
        }

        z: 50
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.topMargin: Math.max(root.topInset, root.isFullscreen ? Theme.spacingM : 0)
        anchors.bottom: parent.bottom
        width: !root.sidebarEnabled ? 0 : (root.effectiveFloatingSidebar ? (_isHidden ? 16 : navRail.railWidth + Theme.spacingM * 2 + Theme.spacingS) : navRail.railWidth + Theme.spacingM)
        visible: root.sidebarEnabled
        clip: true

        Behavior on width {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        HoverHandler {
            id: sidebarHover
            onHoveredChanged: {
                if (hovered) {
                    sidebar._floatingRevealed = true;
                    sidebarHideTimer.stop();
                } else if (root.effectiveFloatingSidebar) {
                    sidebarHideTimer.restart();
                }
            }
        }

        Timer {
            id: sidebarHideTimer
            interval: SettingsData.sidebarAutoHideMs || 1500
            onTriggered: {
                if (root.effectiveFloatingSidebar && !sidebarHover.hovered)
                    sidebar._floatingRevealed = false;
            }
        }

        // Edge reveal pill for floating sidebar
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: parent._isHidden ? 6 : (Theme.spacingS + 5)
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: 76
            radius: 1.5
            color: Theme.primary
            opacity: root.effectiveFloatingSidebar ? (parent._isHidden ? 0.78 : 0.42) : 0.0
            visible: opacity > 0.01
            z: 6
            Behavior on anchors.rightMargin {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }
        }

        // Floating rounded panel background
        Rectangle {
            visible: root.effectiveFloatingSidebar
            opacity: sidebar._isHidden ? 0 : 1
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            anchors.fill: parent
            anchors.topMargin: Theme.spacingS
            anchors.bottomMargin: Theme.spacingM
            anchors.leftMargin: Theme.spacingS
            anchors.rightMargin: Theme.spacingS
            radius: Theme.groupedListOuterRadius ?? 16
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.82, Theme.floatingWindowTransparency))
            border.color: Theme.outlineMedium ?? Theme.outlineVariant
            border.width: 1
            clip: true
        }

        Item {
            id: sidebarContent
            opacity: sidebar._isHidden ? 0 : 1
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            anchors.fill: parent
            anchors.topMargin: Theme.spacingS + (root.effectiveFloatingSidebar ? Theme.spacingS : 0)
            anchors.bottomMargin: Theme.spacingM + (root.effectiveFloatingSidebar ? Theme.spacingS : 0) + Gamepad.bottomInset
            anchors.leftMargin: root.effectiveFloatingSidebar ? Theme.spacingL : Theme.spacingM
            anchors.rightMargin: root.effectiveFloatingSidebar ? Theme.spacingL : 0

            DFlickable {
                anchors.top: parent.top
                anchors.bottom: sidebarDownloadCard.visible ? sidebarDownloadCard.top : bottomRail.top
                anchors.bottomMargin: Theme.spacingS
                anchors.left: parent.left
                anchors.right: parent.right
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, topRailCol.implicitHeight)

                Item {
                    id: topRailCol
                    width: parent.width
                    height: Math.max(parent.height, navRail.implicitHeight)
                    implicitHeight: navRail.implicitHeight

                    AppSidebarRail {
                        id: navRail
                        width: parent.width
                        y: SettingsData.sidebarCentered ? Math.max(0, (parent.height - implicitHeight) / 2) : 0
                        Behavior on y {
                            enabled: Theme.animationsEnabled
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }
                        model: root.sidebarItems
                        currentIndex: root.sidebarItems.findIndex(item => item.key === root.group)
                        onActivated: index => {
                            const entry = root.sidebarItems[index];
                            if (entry !== undefined) {
                                root.wantedGroup = entry.key;
                                root.focusGrid();
                            }
                        }
                    }
                }
            }

            // M3E live download/install card in the left sidebar
            Rectangle {
                id: sidebarDownloadCard

                readonly property var activeDl: Downloads.primary
                readonly property string styleMode: SettingsData.sidebarStyle || "beside"
                readonly property bool isWorking: Downloads.isWorking(activeDl)
                readonly property bool isFailed: activeDl?.stage === "failed"
                readonly property real pct: (activeDl && activeDl.total > 0) ? Math.min(1, Math.max(0, activeDl.done / activeDl.total)) : Downloads.progress
                readonly property string iconName: {
                    const dl = activeDl;
                    if (!dl) return "downloading";
                    if (dl.stage === "failed") return "error";
                    if (dl.stage === "paused") return "pause";
                    if (dl.stage === "unpack") return "unarchive";
                    if (dl.stage === "setup") return "build";
                    if (dl.kind === "artwork") return "image";
                    if (dl.kind === "tool") return "extension";
                    return "downloading";
                }

                visible: false
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: bottomRail.top
                anchors.bottomMargin: Theme.spacingS
                height: visible ? (styleMode === "beside" ? dlBesideCol.implicitHeight + Theme.spacingM * 2 : (styleMode === "below" ? 72 : 52)) : 0
                radius: Theme.groupedListOuterRadius ?? 20
                color: dlCardMouse.containsMouse
                    ? Theme.withAlpha(Theme.surfaceContainerHighest, Math.min(0.95, Theme.floatingWindowTransparency))
                    : Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.88, Theme.floatingWindowTransparency))
                border.width: 1
                border.color: isFailed ? Theme.error : (dlCardMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))
                clip: true

                Behavior on color {
                    enabled: Theme.animationsEnabled
                    ColorAnimation { duration: 140 }
                }
                Behavior on border.color {
                    enabled: Theme.animationsEnabled
                    ColorAnimation { duration: 140 }
                }

                // Icons-only circular wavy progress
                Item {
                    anchors.fill: parent
                    visible: sidebarDownloadCard.styleMode === "icons_only"

                    DCircularWavyProgress {
                        anchors.centerIn: parent
                        width: 34
                        height: 34
                        progress: sidebarDownloadCard.pct
                        indeterminate: (sidebarDownloadCard.activeDl?.total ?? 0) <= 0
                        color: sidebarDownloadCard.isFailed ? Theme.error : (sidebarDownloadCard.isWorking ? Theme.primary : Theme.outline)
                        trackColor: Theme.withAlpha(Theme.surfaceText, 0.16)
                        strokeWidth: 2.5
                        trackStrokeWidth: 2
                        wavelength: 10
                        maxWaveAmplitude: 1.4
                        wavy: sidebarDownloadCard.isWorking
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: sidebarDownloadCard.iconName
                        size: 15
                        color: sidebarDownloadCard.isFailed ? Theme.error : Theme.primary
                    }
                }

                // Below-icons compact card
                Column {
                    anchors.centerIn: parent
                    width: parent.width - Theme.spacingS * 2
                    spacing: 2
                    visible: sidebarDownloadCard.styleMode === "below"

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 30
                        height: 30

                        DCircularWavyProgress {
                            anchors.fill: parent
                            progress: sidebarDownloadCard.pct
                            indeterminate: (sidebarDownloadCard.activeDl?.total ?? 0) <= 0
                            color: sidebarDownloadCard.isFailed ? Theme.error : (sidebarDownloadCard.isWorking ? Theme.primary : Theme.outline)
                            trackColor: Theme.withAlpha(Theme.surfaceText, 0.16)
                            strokeWidth: 2.5
                            trackStrokeWidth: 2
                            wavelength: 10
                            maxWaveAmplitude: 1.3
                            wavy: sidebarDownloadCard.isWorking
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: sidebarDownloadCard.iconName
                            size: 14
                            color: sidebarDownloadCard.isFailed ? Theme.error : Theme.primary
                        }
                    }

                    StyledText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        text: sidebarDownloadCard.activeDl?.total > 0 ? Math.round(sidebarDownloadCard.pct * 100) + "%" : (sidebarDownloadCard.activeDl?.name ?? "")
                    }
                }

                // Full M3E card (matches morphed fullscreen download card)
                Column {
                    id: dlBesideCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingS
                    visible: sidebarDownloadCard.styleMode === "beside"

                    Row {
                        width: parent.width
                        spacing: Theme.spacingS

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            radius: 16
                            color: sidebarDownloadCard.isFailed
                                ? Theme.withAlpha(Theme.error, 0.16)
                                : Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                            DIcon {
                                anchors.centerIn: parent
                                name: sidebarDownloadCard.iconName
                                size: 17
                                color: sidebarDownloadCard.isFailed ? Theme.error : Theme.primary
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - 32 - Theme.spacingS * 2 - (pctPill.visible ? pctPill.width : 0))
                            spacing: 1

                            StyledText {
                                width: parent.width
                                text: sidebarDownloadCard.activeDl
                                    ? (sidebarDownloadCard.activeDl.stage === "unpack"
                                        ? I18n.tr("Installing %1").arg(sidebarDownloadCard.activeDl.name)
                                        : (sidebarDownloadCard.activeDl.kind === "artwork" ? I18n.tr("Fetching Artwork") : sidebarDownloadCard.activeDl.name))
                                    : ""
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.DemiBold
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                            }

                            StyledText {
                                width: parent.width
                                text: Downloads.status(sidebarDownloadCard.activeDl) + (Downloads.names.length > 1 ? (" (+" + (Downloads.names.length - 1) + ")") : "")
                                font.pixelSize: Theme.fontSizeSmall - 2
                                color: sidebarDownloadCard.isFailed ? Theme.error : Theme.surfaceVariantText
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            id: pctPill
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (sidebarDownloadCard.activeDl?.total ?? 0) > 0
                            width: pctText.implicitWidth + Theme.spacingS * 1.4
                            height: 22
                            radius: 11
                            color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                            StyledText {
                                id: pctText
                                anchors.centerIn: parent
                                text: Math.round(sidebarDownloadCard.pct * 100) + "%"
                                font.pixelSize: Theme.fontSizeSmall - 2
                                font.weight: Font.Bold
                                color: Theme.primary
                            }
                        }
                    }

                    M3WaveProgress {
                        width: parent.width
                        height: 10
                        visible: !sidebarDownloadCard.isFailed
                        value: sidebarDownloadCard.pct
                        isPlaying: sidebarDownloadCard.isWorking
                        lineWidth: 2.8
                        wavelength: 18
                        amp: 1.8
                        fillColor: Theme.primary
                        trackColor: Theme.withAlpha(Theme.surfaceText, 0.14)
                        showPlayhead: false
                        roundEnds: true
                    }
                }

                DTooltipHost {
                    anchors.fill: parent
                    enabled: sidebarDownloadCard.styleMode !== "beside"
                    text: sidebarDownloadCard.activeDl ? (sidebarDownloadCard.activeDl.name + " · " + Downloads.status(sidebarDownloadCard.activeDl)) : ""
                }

                MouseArea {
                    id: dlCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (sidebarDownloadCard.activeDl?.kind === "tool")
                            root.storesRequested();
                        else if (sidebarDownloadCard.activeDl?.kind === "artwork")
                            root.settingsRequested();
                        else
                            root.runnersRequested();
                    }
                }
            }

            AppSidebarRail {
                id: bottomRail
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                model: root.isFullscreen
                    ? [
                        { "text": I18n.tr("Add"), "icon": "add" },
                        { "text": I18n.tr("Exit Fullscreen"), "icon": "fullscreen_exit" },
                        { "text": I18n.tr("Stores"), "icon": "storefront" },
                        { "text": I18n.tr("Settings"), "icon": "settings" }
                    ]
                    : [
                        { "text": I18n.tr("Fullscreen"), "icon": "fullscreen" },
                        { "text": I18n.tr("Stores"), "icon": "storefront" },
                        { "text": I18n.tr("Settings"), "icon": "settings" }
                    ]
                currentIndex: -1
                onActivated: index => {
                    if (root.isFullscreen) {
                        if (index === 0)
                            root.addRequested("");
                        else if (index === 1)
                            root.fullscreenToggleRequested();
                        else if (index === 2)
                            root.storesRequested();
                        else
                            root.settingsRequested();
                    } else {
                        if (index === 0)
                            root.fullscreenToggleRequested();
                        else if (index === 1)
                            root.storesRequested();
                        else
                            root.settingsRequested();
                    }
                }
            }
        }
    }

    // Bottom-edge mouse hover reveal zone for the Carousel/Fullscreen filter bar.
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 24
        z: 69
        visible: root.canShowFullscreenBar && !root.asleep

        HoverHandler {
            id: dockEdgeHover
            onHoveredChanged: {
                if (hovered) {
                    dockHoverHideTimer.stop();
                    root.fullscreenBarOpen = true;
                } else {
                    dockHoverHideTimer.restart();
                }
            }
        }
    }

    // Fullscreen icon-only filter strip below the Carousel (rounded corners, revealed via Down on keyboard/controller or bottom-edge hover).
    // Only shown if filter settings are enabled and there is more than one filter option.
    Rectangle {
        id: fullscreenDock

        readonly property bool shown: root.canShowFullscreenBar && root.fullscreenBarOpen && !root.asleep
        readonly property real refCoverHeight: carousel.item?.coverHeight ?? Math.round(Math.max(120, Math.min(root.height * 0.42, SettingsData.coverWidth * 2)))
        readonly property real dockScale: Math.max(0.75, Math.min(1.45, refCoverHeight / 280))
        readonly property real barHeight: Math.round(54 * dockScale)
        readonly property real chipSize: Math.round(40 * dockScale)
        readonly property real iconSize: Math.round(22 * dockScale)
        property int dockIndex: Math.max(0, root.fullscreenFilterItems.findIndex(item => item.key === root.group))

        function activateDockItem(item) {
            if (!item)
                return;
            if (item.key === "wrapped")
                root.fullscreenBarOpen = false;
            root.wantedGroup = item.key;
        }

        z: 70
        focus: shown
        anchors.left: parent.left
        anchors.right: parent.right
        height: barHeight + Gamepad.hintsHeight
        topLeftRadius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
        topRightRadius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: Theme.withAlpha(Theme.hostSurface, (SettingsData.fsUiTransparency ?? 66) / 100)
        border.width: 0
        clip: true
        visible: root.canShowFullscreenBar && y < parent.height + 2
        y: shown ? (parent.height - height) : (parent.height + 4)

        Behavior on y {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        Keys.onUpPressed: {
            root.fullscreenBarOpen = false;
            root.focusGrid();
        }
        Keys.onEscapePressed: {
            root.fullscreenBarOpen = false;
            root.focusGrid();
        }
        Keys.onLeftPressed: {
            const next = Math.max(0, dockIndex - 1);
            if (next !== dockIndex) SoundService.playNav();
            dockIndex = next;
            activateDockItem(root.fullscreenFilterItems[next]);
        }
        Keys.onRightPressed: {
            const next = Math.min(root.fullscreenFilterItems.length - 1, dockIndex + 1);
            if (next !== dockIndex) SoundService.playNav();
            dockIndex = next;
            activateDockItem(root.fullscreenFilterItems[next]);
        }
        Keys.onReturnPressed: {
            activateDockItem(root.fullscreenFilterItems[dockIndex]);
            root.fullscreenBarOpen = false;
            root.focusGrid();
        }

        Timer {
            id: dockHoverHideTimer
            interval: 450
            onTriggered: {
                if (!dockHover.hovered && !dockEdgeHover.hovered && !fullscreenDock.activeFocus)
                    root.fullscreenBarOpen = false;
            }
        }

        HoverHandler {
            id: dockHover
            onHoveredChanged: {
                if (hovered) {
                    dockHoverHideTimer.stop();
                    root.fullscreenBarOpen = true;
                } else {
                    dockHoverHideTimer.restart();
                }
            }
        }

        Flickable {
            id: dockFlick
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: fullscreenDock.barHeight
            anchors.leftMargin: Theme.spacingL
            anchors.rightMargin: Theme.spacingL
            contentWidth: Math.max(width, dockRow.implicitWidth)
            contentHeight: height
            interactive: dockRow.implicitWidth > width
            clip: true

            Row {
                id: dockRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(Theme.spacingM * fullscreenDock.dockScale)

                move: Transition {
                    enabled: Theme.animationsEnabled
                    NumberAnimation { properties: "x"; duration: 240; easing.type: Easing.OutCubic }
                }
                add: Transition {
                    enabled: Theme.animationsEnabled
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "scale"; from: 0.72; to: 1; duration: 240; easing.type: Easing.OutBack }
                    }
                }
                populate: Transition {
                    enabled: Theme.animationsEnabled
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "scale"; from: 0.85; to: 1; duration: 220; easing.type: Easing.OutCubic }
                    }
                }

                Repeater {
                    model: root.fullscreenFilterItems

                    Rectangle {
                        id: filterChip
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: fullscreenDock.activeFocus && fullscreenDock.dockIndex === index
                        readonly property bool isFilterActive: root.group === modelData.key
                        readonly property color iconTint: (isFilterActive || isCurrent) ? Theme.primary : Theme.withAlpha(Theme.surfaceText, dockBtnMouse.containsMouse ? 0.95 : 0.65)

                        width: fullscreenDock.chipSize + Math.round(8 * fullscreenDock.dockScale)
                        height: fullscreenDock.chipSize
                        radius: Theme.cornerRadiusL
                        scale: (isCurrent || dockBtnMouse.containsMouse) ? Theme.coverLift : 1
                        color: isFilterActive
                            ? Theme.withAlpha(Theme.primary, 0.22)
                            : (dockBtnMouse.containsMouse || isCurrent ? Theme.withAlpha(Theme.surfaceText, 0.10) : "transparent")

                        Behavior on scale {
                            enabled: Theme.animationsEnabled
                            NumberAnimation { duration: Theme.expressiveDurations.expressiveFastEffects; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            enabled: Theme.animationsEnabled
                            ColorAnimation { duration: 140 }
                        }

                        // Cover-style squaricle hover/focus ring
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -Theme.currentRingRoom
                            radius: parent.radius + Theme.currentRingRoom
                            color: "transparent"
                            border.width: Theme.currentRingWidth
                            border.color: filterChip.isCurrent ? Theme.focusRingColor : Theme.withAlpha(Theme.surfaceText, 0.5)
                            visible: filterChip.isCurrent || dockBtnMouse.containsMouse
                        }

                        Image {
                            id: chipSvg
                            anchors.centerIn: parent
                            width: fullscreenDock.iconSize
                            height: fullscreenDock.iconSize
                            source: filterChip.modelData.svg
                            sourceSize: Qt.size(Math.max(44, Math.round(fullscreenDock.iconSize * 2)), Math.max(44, Math.round(fullscreenDock.iconSize * 2)))
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: chipSvg
                            source: chipSvg
                            colorization: 1.0
                            colorizationColor: filterChip.iconTint
                            visible: filterChip.modelData.svg !== ""
                        }

                        DIcon {
                            anchors.centerIn: parent
                            visible: filterChip.modelData.svg === ""
                            name: filterChip.modelData.icon
                            filled: filterChip.isFilterActive || filterChip.isCurrent
                            size: fullscreenDock.iconSize
                            color: filterChip.iconTint
                        }

                        DTooltipHost {
                            anchors.fill: parent
                            text: filterChip.modelData.text
                        }

                        MouseArea {
                            id: dockBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                fullscreenDock.dockIndex = index;
                                fullscreenDock.activateDockItem(modelData);
                            }
                        }
                    }
                }
            }
        }
    }

    // Over the views, so Ctrl with the wheel reaches it before they scroll. It takes no clicks, and without Ctrl the
    // wheel goes on to them.
    MouseArea {
        anchors.fill: parent
        anchors.topMargin: root.topInset
        // Fine wheels and touchpads send small turns, which add up to a step a notch at a time.
        property real turned: 0

        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            wheel.accepted = (wheel.modifiers & Qt.ControlModifier) !== 0;
            if (!wheel.accepted)
                return;
            turned += wheel.angleDelta.y;
            if (Math.abs(turned) < 120)
                return;
            root.resize(turned > 0 ? 1 : -1);
            turned = 0;
        }
    }

    HomePage {
        id: homePage
        readonly property bool shown: root.group === "wrapped"
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: (sidebar.visible && !root.effectiveFloatingSidebar) ? sidebar.right : parent.left
        anchors.right: parent.right
        bottomInset: fullscreenDock.shown ? fullscreenDock.height : 0
        showCategoryButton: !sidebar.visible && root.canShowFullscreenBar
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        z: 10

        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        onGameOpened: id => root.gameOpened(id)
        onWrappedRequested: wrappedOverlay.open()
        onAppMenuRequested: root.appMenuRequested()
        onBottomBarRequested: {
            if (root.canShowFullscreenBar) {
                SoundService.playNav();
                root.fullscreenBarOpen = true;
                fullscreenDock.forceActiveFocus();
            }
        }
        onShownChanged: {
            if (shown) {
                focusSection = recentlyPlayed.length > 0 ? 3 : (mostPlayed.length > 0 ? 2 : (topGenres.length > 0 ? 1 : 0));
                syncRecentCarousel();
                keyed = Gamepad.inUse;
                forceActiveFocus(Qt.TabFocusReason);
            }
        }
    }

    WrappedOverlay {
        id: wrappedOverlay
    }
}
