pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// Dedicated M3E controller/keyboard-first Fullscreen Settings overlay with grouped rows,
// real toggle switches, auto-height, inline Sounds & Profile sub-menus, and live preview.
FocusScope {
    id: root

    required property var hostWindow
    property bool opened: false
    property int cursor: 0
    property int pickerCursor: 0
    property string submenu: "" // "", "appearance", "sounds", "profile", "avatars", "banners"

    function imgSrc(kind, val) {
        const s = val || "01.png";
        if (s.startsWith("/") || s.startsWith("file://"))
            return Paths.fileUrl(s);
        return Qt.resolvedUrl((kind === "avatar" ? "../../Assets/avatar/" : "../../Assets/profile/") + s);
    }

    function pickLocalImage(settingKey) {
        Backend.call("dialog.open", { "title": I18n.tr("Choose image"), "filters": [{ "name": "Images", "patterns": ["*.png", "*.jpg", "*.jpeg", "*.webp"] }] }, res => {
            if (res && res.path) {
                SettingsData.set(settingKey, res.path);
                SoundService.playActivate();
            }
        });
    }

    // Forwarded from PadNavigator when menuOpen is true
    function handle(action) {
        const inPicker = submenu === "avatars" || submenu === "banners";
        if (inPicker) {
            const list = submenu === "avatars" ? avatars : banners;
            const cols = submenu === "avatars" ? 6 : 3;
            switch (action) {
            case "left":
                pickerCursor = Math.max(0, pickerCursor - 1);
                SoundService.playNav();
                return;
            case "right":
                pickerCursor = Math.min(list.length - 1, pickerCursor + 1);
                SoundService.playNav();
                return;
            case "up":
                pickerCursor = Math.max(0, pickerCursor - cols);
                SoundService.playNav();
                return;
            case "down":
                pickerCursor = Math.min(list.length - 1, pickerCursor + cols);
                SoundService.playNav();
                return;
            case "accept":
                SettingsData.set(submenu === "avatars" ? "profileAvatar" : "profileBanner", list[pickerCursor]);
                SoundService.playActivate();
                return;
            case "back":
                goBack();
                return;
            case "menu":
                pickLocalImage(submenu === "avatars" ? "profileAvatar" : "profileBanner");
                return;
            }
            return;
        }
        switch (action) {
        case "up":
            stepCursor(-1);
            return;
        case "down":
            stepCursor(1);
            return;
        case "left":
            adjust(-1);
            return;
        case "right":
            adjust(1);
            return;
        case "accept":
            activate();
            return;
        case "menu":
            resetCurrent();
            return;
        case "back":
            goBack();
            return;
        }
    }

    signal filterPreviewRequested(bool show)
    signal profilePreviewRequested(bool show)

    readonly property var avatars: [
        "00a.png","00b.png","00c.png","01.png","02.png","03.png","04.png","05.png",
        "06.png","07.png","08.png","09.png","10.png","11.png","12.png","13.png",
        "14.png","15.png","16.png","17.png","18.png","19.png","20.png","21.png",
        "22.png","23.png","24.png","25.png","26.png","27.png","28.png","29.png",
        "30.png","31.png","32.png","33.png","34.png","35.png","36.png","37.png",
        "38.png","39.png","40.png","41.png","42.png","43.png","44.png","45.png",
        "46.png","47.png"
    ]
    readonly property var banners: [
        "01.png","02.png","03.png","04.png","05.png","06.png","07.png","08.png",
        "09.png","10.png","11.png","12.png","13.png","14.png","15.png","16.png",
        "17.png","18.png","19.png","20.png","21.png","22.png","23.png","24.png",
        "25.png","26.png"
    ]

    readonly property var mainItems: [
        // Group 0: Clock & layout
        { "group": 0, "kind": "toggle", "key": "showStoreLogo", "def": true, "icon": "storefront", "label": I18n.tr("Show store logo"), "carouselOnly": true },
        { "group": 0, "kind": "toggle", "key": "showCarouselPlaytime", "def": true, "icon": "schedule", "label": I18n.tr("Show playtime"), "carouselOnly": true },
        { "group": 0, "kind": "toggle", "key": "showCarouselLastPlayed", "def": true, "icon": "history", "label": I18n.tr("Show last played"), "carouselOnly": true },
        { "group": 0, "kind": "toggle", "key": "showCarouselTags", "def": true, "icon": "sell", "label": I18n.tr("Show tags"), "carouselOnly": true },
        { "group": 0, "kind": "toggle", "key": "showFullscreenClock", "def": true, "icon": "schedule", "label": I18n.tr("Show clock pill") },
        { "group": 0, "kind": "toggle", "key": "fullscreenClockSeconds", "def": false, "icon": "timer", "label": I18n.tr("Show seconds") },
        // Group 1: Filters (live bottom bar preview)
        { "group": 1, "kind": "toggle", "key": "showHomeFilter", "def": true, "icon": "home", "label": I18n.tr("Home tab"), "previewFilter": true, "carouselOnly": true },
        { "group": 1, "kind": "toggle", "key": "showInstalledFilter", "def": true, "icon": "download_done", "label": I18n.tr("Installed filter"), "previewFilter": true, "carouselOnly": true },
        { "group": 1, "kind": "toggle", "key": "showPlatformFilters", "def": true, "icon": "storefront", "label": I18n.tr("Platform filters"), "previewFilter": true, "carouselOnly": true },
        { "group": 1, "kind": "toggle", "key": "showCollectionFilters", "def": true, "icon": "collections_bookmark", "label": I18n.tr("Collections filter"), "previewFilter": true, "carouselOnly": true },
        { "group": 1, "kind": "submenu", "key": "filters", "icon": "reorder", "label": I18n.tr("Reorder filter bar"), "previewFilter": true, "carouselOnly": true },
        // Group 2: Inline sub-menus
        { "group": 2, "kind": "submenu", "key": "appearance", "icon": "palette", "label": I18n.tr("Appearance") },
        { "group": 2, "kind": "submenu", "key": "sounds", "icon": "volume_up", "label": I18n.tr("Sounds") },
        { "group": 2, "kind": "submenu", "key": "profile", "icon": "person", "label": I18n.tr("Profile") },
        // Group 3: System
        { "group": 3, "kind": "submenu", "key": "defaultFilter", "icon": "bookmark", "label": I18n.tr("Default category on launch"), "carouselOnly": true },
        { "group": 3, "kind": "toggle", "key": "startFullscreen", "def": false, "icon": "fullscreen", "label": I18n.tr("Start in fullscreen") },
        { "group": 3, "kind": "action", "key": "all", "icon": "settings", "label": I18n.tr("Open all settings…") }
    ]

    readonly property var baseFilterOrderEntries: {
        const list = [
            { "key": "wrapped", "icon": "home", "label": I18n.tr("Home") },
            { "key": "", "icon": "sports_esports", "label": I18n.tr("All Games") },
            { "key": "installed", "icon": "download_done", "label": I18n.tr("Installed") },
            { "key": "favorites", "icon": "star", "label": I18n.tr("Favorites") }
        ];
        const stores = [
            ["steam", "Steam", "sports_esports"], ["epic", "Epic", "storefront"], ["gog", "GOG", "storefront"],
            ["amazon", "Amazon", "storefront"], ["ubisoft", "Ubisoft", "storefront"], ["ea", "EA", "storefront"],
            ["battlenet", "Battle.net", "storefront"], ["psn", "PlayStation", "storefront"], ["itchio", "itch.io", "storefront"],
            ["zoom", "ZOOM", "storefront"], ["humble", "Humble", "storefront"]
        ];
        for (const st of stores)
            list.push({ "key": "store:" + st[0], "icon": st[2], "label": st[1] });
        for (const name of Games.allCollections)
            list.push({ "key": "in:" + name, "icon": SettingsData.collectionIcon(name), "label": name });
        list.push({ "key": "hidden", "icon": "visibility_off", "label": I18n.tr("Hidden") });
        return list;
    }

    readonly property var orderedFilterItems: {
        const saved = Array.from(SettingsData.filterOrder || []);
        const byKey = {};
        for (const e of baseFilterOrderEntries) byKey[e.key] = e;
        const out = [];
        for (const k of saved) {
            if (byKey[k]) {
                out.push({ "group": 0, "kind": "order", "key": byKey[k].key, "icon": byKey[k].icon, "label": byKey[k].label, "previewFilter": true });
                delete byKey[k];
            }
        }
        for (const e of baseFilterOrderEntries) {
            if (byKey[e.key])
                out.push({ "group": 0, "kind": "order", "key": e.key, "icon": e.icon, "label": e.label, "previewFilter": true });
        }
        out.push({ "group": 1, "kind": "action", "key": "back", "icon": "arrow_back", "label": I18n.tr("Back") });
        return out;
    }

    property int grabbedFilterIndex: -1
    property real _mainPanelHeight: 0
    property int dragFilterFrom: -1

    readonly property var _filterLogoMap: ({
        "": "all.png",
        "installed": "installed.png",
        "favorites": "favorite.png",
        "store:steam": "steam.png",
        "store:epic": "epic.png",
        "store:gog": "gog.png",
        "store:amazon": "amazon.png",
        "store:ubisoft": "ubisoft.png",
        "store:ea": "ea.png",
        "store:battlenet": "battlenet.png",
        "store:psn": "playstation.png",
        "store:itchio": "itchio.png",
        "store:humble": "humble.png"
    })

    function filterLogoUrl(key) {
        const f = _filterLogoMap[key] ?? "";
        return f ? Qt.resolvedUrl("../../Assets/logos/" + f).toString() : "";
    }

    function isFilterHidden(key) {
        return Array.from(SettingsData.hiddenFilters || []).includes(key);
    }

    function toggleFilterHidden(key) {
        const arr = Array.from(SettingsData.hiddenFilters || []);
        const idx = arr.indexOf(key);
        if (idx >= 0) arr.splice(idx, 1);
        else arr.push(key);
        SettingsData.hiddenFilters = arr;
        SoundService.playActivate();
    }

    function moveFilterOrder(idx, delta) {
        const onlyFilters = orderedFilterItems.filter(it => it.kind === "order");
        const to = idx + delta;
        if (idx < 0 || idx >= onlyFilters.length || to < 0 || to >= onlyFilters.length)
            return;
        const keys = onlyFilters.map(it => it.key);
        const moved = keys.splice(idx, 1)[0];
        keys.splice(to, 0, moved);
        SettingsData.filterOrder = keys;
        cursor = to;
        if (grabbedFilterIndex >= 0)
            grabbedFilterIndex = to;
        SoundService.playNav();
    }

    readonly property var soundItems: [
        { "group": 0, "kind": "toggle", "key": "uiSoundsEnabled", "def": true, "icon": "volume_up", "label": I18n.tr("Master audio") },
        { "group": 1, "kind": "toggle", "key": "soundNav", "def": true, "icon": "navigation", "label": I18n.tr("Navigation") },
        { "group": 1, "kind": "toggle", "key": "soundBgMusic", "def": true, "icon": "music_note", "label": I18n.tr("Background sound") },
        { "group": 1, "kind": "toggle", "key": "soundFullscreenTunes", "def": true, "icon": "library_music", "label": I18n.tr("Carousel view game tunes") },
        { "group": 1, "kind": "toggle", "key": "soundGameTunes", "def": true, "icon": "audiotrack", "label": I18n.tr("Detail view game tunes") },
        { "group": 1, "kind": "toggle", "key": "soundNotifications", "def": true, "icon": "notifications", "label": I18n.tr("Notifications") },
        { "group": 1, "kind": "toggle", "key": "soundEnterExit", "def": true, "icon": "swap_horiz", "label": I18n.tr("Entering & exiting") },
        { "group": 1, "kind": "toggle", "key": "soundIntroVideo", "def": true, "icon": "movie", "label": I18n.tr("Intro video") },
        { "group": 1, "kind": "toggle", "key": "soundTrailers", "def": true, "icon": "videocam", "label": I18n.tr("Trailers") },
        { "group": 2, "kind": "action", "key": "back", "icon": "arrow_back", "label": I18n.tr("Back") }
    ]

    readonly property var profileItems: [
        { "group": 0, "kind": "submenu", "key": "avatars", "icon": "face", "label": I18n.tr("Avatar") },
        { "group": 0, "kind": "submenu", "key": "banners", "icon": "wallpaper", "label": I18n.tr("Banner") },
        { "group": 1, "kind": "text", "key": "profileName", "def": "Player", "icon": "badge", "label": I18n.tr("Name") },
        { "group": 1, "kind": "text", "key": "profileBadge", "def": "PRO", "icon": "workspace_premium", "label": I18n.tr("Tag") },
        { "group": 2, "kind": "action", "key": "back", "icon": "arrow_back", "label": I18n.tr("Back") }
    ]

    readonly property bool onDetailPage: !!(hostWindow?.gameId)

    readonly property var appearanceItems: [
        { "group": 0, "kind": "toggle", "key": "solarisDetailPanel", "def": true, "icon": "dashboard", "label": I18n.tr("Solaris detail panel") },
        { "group": 0, "kind": "toggle", "key": "showDlc", "def": true, "icon": "extension", "label": I18n.tr("Show DLC") },
        { "group": 1, "kind": "slider", "key": "carouselDimming", "def": 40, "icon": "contrast", "label": I18n.tr("Artwork darkening"), "min": 0, "max": 100, "step": 5, "unit": "%" },
        { "group": 1, "kind": "slider", "key": "popupBackdropDim", "def": 30, "icon": "layers", "label": I18n.tr("Popup backdrop"), "min": 0, "max": 100, "step": 5, "unit": "%" },
        { "group": 1, "kind": "slider", "key": "carouselUnfocusedDim", "def": 15, "icon": "opacity", "label": I18n.tr("Unfocused card fade"), "min": 0, "max": 80, "step": 5, "unit": "%", "carouselOnly": true },
        { "group": 2, "kind": "slider", "key": "fsCornerRadius", "def": 16, "icon": "rounded_corner", "label": I18n.tr("UI rounded corners"), "min": 0, "max": 32, "step": 2, "unit": "px" },
        { "group": 2, "kind": "slider", "key": "fsCoverRadius", "def": 14, "icon": "crop_square", "label": I18n.tr("Cover rounded corners"), "min": 0, "max": 32, "step": 2, "unit": "px" },
        { "group": 3, "kind": "slider", "key": "fsCoverSize", "def": 210, "icon": "aspect_ratio", "label": I18n.tr("Cover size"), "min": 140, "max": 320, "step": 10, "unit": "px", "carouselOnly": true },
        { "group": 3, "kind": "slider", "key": "fsUiTransparency", "def": 65, "icon": "opacity", "label": I18n.tr("UI opacity"), "min": 20, "max": 100, "step": 5, "unit": "%" },
        { "group": 4, "kind": "action", "key": "back", "icon": "arrow_back", "label": I18n.tr("Back") }
    ]

    function rowDisabled(it) {
        if (!onDetailPage) return false;
        if (submenu === "sounds") return false;
        if (submenu === "") {
            return it?.key !== "sounds" && it?.key !== "appearance" && it?.key !== "back";
        }
        return !!it?.carouselOnly;
    }

    function stepCursor(delta) {
        const n = items.length;
        if (n === 0) return;
        // When a filter row is picked up (grabbed), Up/Down reorders it via DReorderList.move so animation matches mouse drag.
        if (submenu === "filters" && grabbedFilterIndex >= 0) {
            const count = filterReorderList.count;
            const to = grabbedFilterIndex + delta;
            if (to >= 0 && to < count) {
                filterReorderList.move(grabbedFilterIndex, delta);
                cursor = to;
                grabbedFilterIndex = to;
                SoundService.playNav();
            }
            return;
        }
        let next = cursor;
        for (let i = 0; i < n; i++) {
            next = (next + delta + n) % n;
            if (!rowDisabled(items[next])) {
                cursor = next;
                SoundService.playNav();
                return;
            }
        }
    }

    readonly property var defaultFilterChoiceItems: {
        const out = orderedFilterItems
            .filter(it => it.kind === "order")
            .map(it => ({ "group": 0, "kind": "defaultChoice", "key": it.key, "icon": it.icon, "label": it.label }));
        out.push({ "group": 1, "kind": "action", "key": "back", "icon": "arrow_back", "label": I18n.tr("Back") });
        return out;
    }

    readonly property var items: submenu === "appearance" ? appearanceItems : (submenu === "sounds" ? soundItems : (submenu === "profile" ? profileItems : (submenu === "filters" ? orderedFilterItems : (submenu === "defaultFilter" ? defaultFilterChoiceItems : mainItems))))

    function applyFilterOrderIndices(indices) {
        const onlyFilters = orderedFilterItems.filter(it => it.kind === "order");
        const nextKeys = indices.map(i => onlyFilters[i]?.key).filter(k => k !== undefined);
        if (nextKeys.length === onlyFilters.length)
            SettingsData.filterOrder = nextKeys;
    }

    function ensureRowVisible() {
        if (submenu !== "filters")
            return;
        const step = 52 + (Theme.groupedListGap ?? 4);
        const top = cursor * step;
        const bottom = top + 52;
        if (top < filterReorderFlick.contentY + 6)
            filterReorderFlick.contentY = Math.max(0, top - 6);
        else if (bottom > filterReorderFlick.contentY + filterReorderFlick.height - 6)
            filterReorderFlick.contentY = Math.max(0, Math.min(filterReorderFlick.contentHeight - filterReorderFlick.height, bottom - filterReorderFlick.height + 6));
    }

    onCursorChanged: {
        _syncFilterPreview();
        ensureRowVisible();
    }
    onSubmenuChanged: _syncPreviews()
    onOpenedChanged: {
        if (!opened) {
            filterPreviewRequested(false);
            profilePreviewRequested(false);
        } else {
            _syncPreviews();
        }
    }

    function ensurePickerVisible() {
        const isAvatar = submenu === "avatars";
        const cols = isAvatar ? 6 : 3;
        const cellH = (isAvatar ? 58 : 54) + Theme.spacingS;
        const row = Math.floor(pickerCursor / cols);
        const top = row * cellH;
        const bottom = top + cellH;
        if (top < pickerFlick.contentY)
            pickerFlick.contentY = Math.max(0, top);
        else if (bottom > pickerFlick.contentY + pickerFlick.height)
            pickerFlick.contentY = Math.max(0, bottom - pickerFlick.height + Theme.spacingS);
    }

    onPickerCursorChanged: ensurePickerVisible()

    function _syncPreviews() {
        _syncFilterPreview();
        profilePreviewRequested(opened && (submenu === "profile" || submenu === "avatars" || submenu === "banners"));
    }

    function _syncFilterPreview() {
        const it = items[cursor];
        filterPreviewRequested(opened && submenu === "" && !!(it?.previewFilter));
    }

    function open() {
        submenu = onDetailPage ? "appearance" : "";
        cursor = 0;
        opened = true;
        keyTrap.forceActiveFocus();
        _syncFilterPreview();
        SoundService.playEnterDetails();
    }

    function close() {
        if (!opened)
            return;
        opened = false;
        filterPreviewRequested(false);
        profilePreviewRequested(false);
        hostWindow.focusContent();
        SoundService.playExitDetails();
    }

    function resetCurrent() {
        const it = items[cursor];
        if (!it)
            return;
        if (it.kind === "order") {
            toggleFilterHidden(it.key);
            return;
        }
        if (it.def === undefined)
            return;
        SettingsData.set(it.key, it.def);
        SoundService.playNav();
    }

    function goBack() {
        if (submenu === "filters" && grabbedFilterIndex >= 0) {
            grabbedFilterIndex = -1;
            SoundService.playActivate();
            return;
        }
        if (submenu === "avatars" || submenu === "banners") {
            submenu = "profile";
            cursor = 0;
            _syncPreviews();
            return;
        }
        if (submenu !== "") {
            submenu = "";
            cursor = 0;
            grabbedFilterIndex = -1;
            _syncPreviews();
            return;
        }
        close();
    }

    function adjust(delta) {
        const it = items[cursor];
        if (!it || rowDisabled(it))
            return;
        if (it.kind === "order") {
            moveFilterOrder(cursor, delta);
        } else if (it.kind === "slider") {
            const cur = Number(SettingsData[it.key] ?? 0);
            const next = Math.max(it.min, Math.min(it.max, cur + delta * it.step));
            SettingsData.set(it.key, next);
            SoundService.playNav();
        } else if (it.kind === "cycle") {
            const arr = it.list || [];
            if (arr.length === 0) return;
            const idx = Math.max(0, arr.indexOf(SettingsData[it.key]));
            const next = arr[(idx + delta + arr.length) % arr.length];
            SettingsData.set(it.key, next);
            SoundService.playNav();
        } else if (it.kind === "toggle") {
            SettingsData.set(it.key, !SettingsData[it.key]);
            SoundService.playActivate();
        }
    }

    function activate() {
        const it = items[cursor];
        if (!it || rowDisabled(it))
            return;
        if (it.kind === "order") {
            grabbedFilterIndex = (grabbedFilterIndex === cursor) ? -1 : cursor;
            SoundService.playActivate();
            return;
        }
        if (it.kind === "defaultChoice") {
            SettingsData.set("defaultFilterFullscreen", it.key);
            SoundService.playActivate();
            submenu = "";
            cursor = 0;
            return;
        }
        if (it.kind === "toggle") {
            SettingsData.set(it.key, !SettingsData[it.key]);
            SoundService.playActivate();
        } else if (it.kind === "cycle") {
            adjust(1);
        } else if (it.kind === "submenu") {
            submenu = it.key;
            cursor = 0;
            SoundService.playActivate();
        } else if (it.kind === "action") {
            if (it.key === "back") {
                goBack();
                return;
            }
            close();
            if (it.key === "profileFull")
                hostWindow.openSettings(11);
            else
                hostWindow.openSettings(10);
        }
    }

    anchors.fill: parent
    z: 60
    visible: opened || panel.x > -panel.width - 20

    // Darken everything outside the settings panel so the panel & live preview pop clearly
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.opened ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180 } }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Rectangle {
        id: panel
        width: Math.min(480, Math.round(parent.width * 0.44))
        readonly property real maxPanelH: parent.height - Theme.spacingXL * 2 - Gamepad.bottomInset
        readonly property real naturalH: Math.min(maxPanelH, contentCol.implicitHeight + Theme.spacingL * 2)
        height: root.submenu === "filters" && root._mainPanelHeight > 0 ? Math.min(maxPanelH, root._mainPanelHeight) : naturalH
        onNaturalHChanged: {
            if (root.submenu === "" && root.opened && naturalH > 200)
                root._mainPanelHeight = naturalH;
        }
        x: root.opened ? Theme.spacingL : -width - 20
        anchors.verticalCenter: parent.verticalCenter
        radius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
        color: Theme.withAlpha(Theme.hostSurface, (SettingsData.fsUiTransparency ?? 66) / 100)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
        clip: true

        Behavior on x {
            enabled: Theme.animationsEnabled
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            enabled: Theme.animationsEnabled
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        Item {
            id: keyTrap
            focus: true
            Keys.onUpPressed: event => { root.handle("up"); event.accepted = true; }
            Keys.onDownPressed: event => { root.handle("down"); event.accepted = true; }
            Keys.onLeftPressed: event => { root.handle("left"); event.accepted = true; }
            Keys.onRightPressed: event => { root.handle("right"); event.accepted = true; }
            Keys.onReturnPressed: event => { root.handle("accept"); event.accepted = true; }
            Keys.onSpacePressed: event => { root.handle("accept"); event.accepted = true; }
            Keys.onEscapePressed: event => { root.handle("back"); event.accepted = true; }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_B || event.key === Qt.Key_Backspace) {
                    root.handle("back");
                    event.accepted = true;
                } else if (event.key === Qt.Key_R || event.key === Qt.Key_Y || event.key === Qt.Key_X) {
                    root.handle("menu");
                    event.accepted = true;
                }
            }
        }

        MouseArea { anchors.fill: parent }

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            Row {
                spacing: Theme.spacingS
                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.submenu === "appearance" ? "palette" : (root.submenu === "sounds" ? "volume_up" : ((root.submenu === "profile" || root.submenu === "avatars" || root.submenu === "banners") ? "person" : "display_settings"))
                    size: Theme.iconSizeMedium
                    color: Theme.primary
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.submenu === "appearance" ? I18n.tr("Fullscreen Appearance") : (root.submenu === "sounds" ? I18n.tr("Sounds") : (root.submenu === "avatars" ? I18n.tr("Choose Avatar") : (root.submenu === "banners" ? I18n.tr("Choose Banner") : (root.submenu === "profile" ? I18n.tr("Profile") : I18n.tr("Fullscreen Settings")))))
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                }
            }

            DFlickable {
                id: pickerFlick
                visible: root.submenu === "avatars" || root.submenu === "banners"
                width: parent.width
                height: Math.min(390, pickerFlow.implicitHeight + Theme.spacingM * 2)
                contentHeight: pickerFlow.implicitHeight + Theme.spacingM
                clip: true

                Behavior on contentY { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Flow {
                    id: pickerFlow
                    readonly property int cols: root.submenu === "avatars" ? 6 : 3
                    readonly property int tileW: root.submenu === "avatars" ? 58 : 132
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6
                    width: cols * tileW + (cols - 1) * Theme.spacingS
                    spacing: Theme.spacingS

                    Repeater {
                        model: root.submenu === "avatars" ? root.avatars : (root.submenu === "banners" ? root.banners : [])

                        Item {
                            id: pickerTile
                            required property string modelData
                            required property int index
                            readonly property bool isAvatar: root.submenu === "avatars"
                            readonly property bool picked: isAvatar ? (SettingsData.profileAvatar === modelData) : (SettingsData.profileBanner === modelData)
                            readonly property bool focused: root.pickerCursor === index
                            width: isAvatar ? 58 : 132
                            height: isAvatar ? 58 : 54
                            scale: focused ? 1.07 : 1.0
                            z: focused ? 2 : 0
                            Behavior on scale { enabled: Theme.animationsEnabled; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                            ClippingRectangle {
                                anchors.fill: parent
                                radius: pickerTile.isAvatar ? 29 : (SettingsData.fsCornerRadius ?? Theme.cornerRadiusM)
                                color: Theme.surfaceContainerHighest

                                Image {
                                    anchors.fill: parent
                                    source: root.imgSrc(pickerTile.isAvatar ? "avatar" : "banner", pickerTile.modelData)
                                    fillMode: Image.PreserveAspectCrop
                                }
                            }

                            // Crisp focus / selected ring painted ON TOP of the clipped image
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: (pickerTile.isAvatar ? 29 : (SettingsData.fsCornerRadius ?? Theme.cornerRadiusM)) + 3
                                color: "transparent"
                                border.width: pickerTile.focused ? 3 : 2
                                border.color: pickerTile.focused ? Theme.focusRingColor : Theme.primary
                                visible: pickerTile.focused || pickerTile.picked
                                z: 3
                            }

                            // Selected tickmark badge on bottom-right corner
                            Rectangle {
                                visible: pickerTile.picked
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: -2
                                width: 20
                                height: 20
                                radius: 10
                                color: Theme.primary
                                border.width: 2
                                border.color: Theme.hostSurface
                                z: 4

                                DIcon {
                                    anchors.centerIn: parent
                                    name: "check"
                                    size: 12
                                    color: Theme.onPrimary ?? "#ffffff"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.pickerCursor = pickerTile.index;
                                    SettingsData.set(pickerTile.isAvatar ? "profileAvatar" : "profileBanner", pickerTile.modelData);
                                    SoundService.playActivate();
                                }
                            }
                        }
                    }
                }
            }

            // Official dux-music style DReorderList + DDragHandle for Reorder filter bar page
            Flickable {
                id: filterReorderFlick
                visible: root.submenu === "filters"
                width: parent.width
                height: Math.max(120, panel.height - Theme.spacingL * 2 - 84)
                contentWidth: width
                contentHeight: filterReorderList.implicitHeight + Theme.spacingXS * 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Behavior on contentY {
                    enabled: Theme.animationsEnabled && filterReorderList.draggingIndex < 0
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                DReorderList {
                    id: filterReorderList
                    x: 6
                    width: parent.width - 12
                    y: Theme.spacingXS
                    spacing: Theme.groupedListGap ?? 4
                    flickable: filterReorderFlick
                    model: root.orderedFilterItems.filter(it => it.kind === "order")
                    onReordered: indices => root.applyFilterOrderIndices(indices)

                    delegate: DListItem {
                        id: frRow
                        required property var modelData
                        required property int index
                        readonly property bool isHiddenRow: root.isFilterHidden(modelData.key)
                        readonly property bool isGrabbed: root.grabbedFilterIndex === index
                        readonly property bool isCursorOn: root.cursor === index
                        readonly property bool isDragging: filterReorderList.draggingIndex === index
                        readonly property string logoUrl: root.filterLogoUrl(modelData.key)

                        width: filterReorderList.width
                        height: 52
                        focusPolicy: Qt.ClickFocus
                        surfaceColor: (isGrabbed || isDragging)
                            ? Theme.withAlpha(Theme.primary, 0.28)
                            : (isCursorOn
                                ? Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)
                                : Theme.withAlpha(Theme.surfaceContainerHighest, 0.58))
                        firstInGroup: isCursorOn || isGrabbed || isDragging || filterReorderList.order.indexOf(index) === 0
                        lastInGroup: isCursorOn || isGrabbed || isDragging || filterReorderList.order.indexOf(index) === filterReorderList.count - 1
                        z: (isDragging || isGrabbed) ? 50 : 1
                        pressCancelled: isDragging
                        opacity: isHiddenRow ? 0.45 : 1
                        scale: (isDragging || isGrabbed) ? 1.02 : 1.0
                        Behavior on scale { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            topLeftRadius: frRow.firstInGroup ? (Theme.groupedListOuterRadius ?? 14) : (Theme.groupedListInnerRadius ?? 4)
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: frRow.lastInGroup ? (Theme.groupedListOuterRadius ?? 14) : (Theme.groupedListInnerRadius ?? 4)
                            bottomRightRadius: bottomLeftRadius
                            border.width: ((frRow.isCursorOn && Gamepad.inUse) || frRow.isGrabbed || frRow.isDragging) ? 2 : 0
                            border.color: (frRow.isGrabbed || frRow.isDragging) ? Theme.primary : Theme.focusRingColor
                            visible: frRow.isCursorOn || frRow.isGrabbed || frRow.isDragging
                        }

                        DDragHandle {
                            id: frHandle
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            coordinateItem: filterReorderList
                            label: frRow.modelData.label
                            dragging: frRow.isDragging
                            canMoveUp: filterReorderList.order.indexOf(frRow.index) > 0
                            canMoveDown: filterReorderList.order.indexOf(frRow.index) < filterReorderList.count - 1
                            onStarted: position => {
                                root.cursor = frRow.index;
                                filterReorderList.begin(frRow.index, position);
                            }
                            onMoved: position => filterReorderList.dragTo(position)
                            onFinished: filterReorderList.finish()
                            onDragCanceled: filterReorderList.cancel()
                            onMoveRequested: delta => filterReorderList.move(frRow.index, delta)
                        }

                        // Theme-aware store/filter icon (MultiEffect tint matches light & dark theme)
                        Item {
                            id: frIconSlot
                            anchors.left: frHandle.right
                            anchors.leftMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20

                            Image {
                                id: frLogoImg
                                anchors.fill: parent
                                visible: false
                                source: frRow.logoUrl
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }
                            MultiEffect {
                                anchors.fill: frLogoImg
                                visible: frRow.logoUrl !== ""
                                source: frLogoImg
                                colorization: 1.0
                                colorizationColor: frRow.isCursorOn || frRow.isGrabbed ? Theme.primary : Theme.surfaceText
                            }
                            DIcon {
                                anchors.centerIn: parent
                                visible: frRow.logoUrl === ""
                                name: frRow.modelData.icon
                                size: 20
                                color: frRow.isCursorOn || frRow.isGrabbed ? Theme.primary : Theme.surfaceVariantText
                            }
                        }

                        StyledText {
                            anchors.left: frIconSlot.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.right: frRightSlot.left
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            text: frRow.modelData.label
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: frRow.isCursorOn ? Font.DemiBold : Font.Normal
                            font.strikeout: frRow.isHiddenRow
                            color: frRow.isCursorOn ? Theme.primary : Theme.surfaceText
                            elide: Text.ElideRight
                        }

                        Row {
                            id: frRightSlot
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            PadButton {
                                visible: frRow.isCursorOn && Gamepad.hinting
                                button: "accept"
                                size: 18
                                tint: frRow.isGrabbed ? Theme.primary : Theme.surfaceVariantText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            StyledText {
                                visible: frRow.isGrabbed
                                text: "↑↓"
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: frRow.isHiddenRow ? "visibility_off" : "visibility"
                                size: 18
                                color: frRow.isHiddenRow ? Theme.surfaceVariantText : Theme.primary
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleFilterHidden(frRow.modelData.key)
                                }
                            }
                        }

                        onClicked: {
                            root.cursor = frRow.index;
                            root.grabbedFilterIndex = (root.grabbedFilterIndex === frRow.index) ? -1 : frRow.index;
                            SoundService.playActivate();
                        }
                    }

                    // Drop placement indicator line showing exactly where the dragged/grabbed filter will land
                    Rectangle {
                        id: dropIndicator
                        readonly property int activeIdx: filterReorderList.draggingIndex >= 0 ? filterReorderList.draggingIndex : root.grabbedFilterIndex
                        readonly property int targetSlot: activeIdx >= 0 ? filterReorderList.order.indexOf(activeIdx) : -1
                        visible: targetSlot >= 0
                        z: 60
                        x: 6
                        width: filterReorderList.width
                        height: 3
                        radius: 2
                        color: Theme.primary
                        y: targetSlot >= 0 ? (targetSlot * (52 + filterReorderList.spacing) + 52 + filterReorderList.spacing / 2 - 1.5) : 0
                        Behavior on y { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                }
            }

            Flickable {
                id: rowsFlick
                visible: root.submenu !== "avatars" && root.submenu !== "banners" && root.submenu !== "filters"
                width: parent.width
                height: rowsCol.implicitHeight
                contentWidth: width
                contentHeight: rowsCol.implicitHeight
                clip: false
                interactive: false

                Column {
                    id: rowsCol
                    width: parent.width
                    spacing: Theme.groupedListGap ?? 4

                Repeater {
                    model: root.items

                    Item {
                        required property var modelData
                        required property int index
                        readonly property int prevGroup: index > 0 ? root.items[index - 1].group : modelData.group
                        readonly property int nextGroup: index < root.items.length - 1 ? root.items[index + 1].group : modelData.group
                        readonly property bool startsGroup: index === 0 || modelData.group !== prevGroup
                        readonly property bool endsGroup: index === root.items.length - 1 || modelData.group !== nextGroup
                        readonly property real topGap: (index > 0 && startsGroup) ? Theme.spacingS : 0
                        readonly property bool isDisabled: root.rowDisabled(modelData)
                        readonly property bool isGrabbed: modelData.kind === "order" && root.grabbedFilterIndex === index
                        readonly property bool isFilterHiddenRow: modelData.kind === "order" && root.isFilterHidden(modelData.key)
                        readonly property bool focused: !isDisabled && root.cursor === index
                        readonly property bool roundAll: focused || isGrabbed || (!isDisabled && rowMouse.containsMouse)
                        readonly property real outerR: Theme.groupedListOuterRadius ?? 14
                        readonly property real innerR: Theme.groupedListInnerRadius ?? 4

                        width: rowsCol.width
                        height: rowCard.height + topGap
                        z: isGrabbed ? 50 : 1
                        scale: isGrabbed ? 1.03 : 1.0
                        opacity: isDisabled ? 0.42 : (isFilterHiddenRow ? 0.48 : 1)

                        Behavior on scale {
                            enabled: Theme.animationsEnabled
                            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            enabled: Theme.animationsEnabled
                            NumberAnimation { duration: 160 }
                        }

                        Rectangle {
                            id: rowCard
                            y: parent.topGap
                            width: parent.width
                            height: modelData.kind === "slider" ? 102 : 52
                            topLeftRadius: (parent.startsGroup || parent.roundAll) ? parent.outerR : parent.innerR
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: (parent.endsGroup || parent.roundAll) ? parent.outerR : parent.innerR
                            bottomRightRadius: bottomLeftRadius
                            color: parent.isGrabbed
                                ? Theme.withAlpha(Theme.primary, 0.28)
                                : (parent.focused
                                    ? Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)
                                    : Theme.withAlpha(Theme.surfaceContainerHighest, 0.58))
                            border.width: ((parent.focused && Gamepad.inUse) || parent.isGrabbed) ? Theme.currentRingWidth : 0
                            border.color: parent.isGrabbed ? Theme.primary : Theme.focusRingColor

                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 130 } }

                            Row {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.leftMargin: Theme.spacingL
                                anchors.rightMargin: Theme.spacingL
                                height: 52
                                spacing: Theme.spacingM

                                // Mouse drag handle on Reorder filter bar rows
                                DIcon {
                                    id: dragHandle
                                    visible: modelData.kind === "order"
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "drag_indicator"
                                    size: 18
                                    color: parent.parent.parent.isGrabbed ? Theme.primary : Theme.surfaceVariantText
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        cursorShape: Qt.SizeVerCursor
                                        property real startY: 0
                                        onPressed: mouse => {
                                            root.dragFilterFrom = index;
                                            root.grabbedFilterIndex = index;
                                            root.cursor = index;
                                            startY = mapToItem(rowsCol, mouse.x, mouse.y).y;
                                        }
                                        onPositionChanged: mouse => {
                                            if (root.dragFilterFrom < 0) return;
                                            const curY = mapToItem(rowsCol, mouse.x, mouse.y).y;
                                            const step = 52 + (Theme.groupedListGap ?? 4);
                                            const delta = Math.round((curY - startY) / step);
                                            if (delta !== 0) {
                                                root.moveFilterOrder(root.dragFilterFrom, delta > 0 ? 1 : -1);
                                                root.dragFilterFrom = root.grabbedFilterIndex;
                                                startY += (delta > 0 ? step : -step);
                                            }
                                        }
                                        onReleased: { root.dragFilterFrom = -1; root.grabbedFilterIndex = -1; }
                                        onCanceled: { root.dragFilterFrom = -1; root.grabbedFilterIndex = -1; }
                                    }
                                }

                                // Actual store/filter logo image when available, else Material icon
                                Item {
                                    width: 20
                                    height: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    readonly property string logoUrl: modelData.kind === "order" ? root.filterLogoUrl(modelData.key) : ""
                                    Image {
                                        anchors.fill: parent
                                        visible: parent.logoUrl !== ""
                                        source: parent.logoUrl
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                    }
                                    DIcon {
                                        anchors.centerIn: parent
                                        visible: parent.logoUrl === ""
                                        name: modelData.icon
                                        size: 20
                                        color: parent.parent.parent.parent.focused ? Theme.primary : Theme.surfaceVariantText
                                    }
                                }

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - 20 - (modelData.kind === "order" ? 26 : 0) - Theme.spacingM * 2 - controlSlot.width)
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: parent.parent.parent.focused ? Font.DemiBold : Font.Normal
                                    font.strikeout: parent.parent.parent.isFilterHiddenRow
                                    color: parent.parent.parent.focused ? Theme.primary : Theme.surfaceText
                                    elide: Text.ElideRight
                                }

                                Item {
                                    id: controlSlot
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: modelData.kind === "toggle" ? 44 : (modelData.kind === "text" ? 150 : (modelData.kind === "order" ? 96 : Math.max(24, valTxt.implicitWidth)))
                                    height: modelData.kind === "text" ? 34 : 26

                                    Row {
                                        visible: modelData.kind === "order"
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6

                                        PadButton {
                                            visible: parent.parent.parent.parent.parent.focused && Gamepad.hinting
                                            button: "accept"
                                            size: 18
                                            tint: parent.parent.parent.parent.parent.isGrabbed ? Theme.primary : Theme.surfaceVariantText
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        StyledText {
                                            visible: parent.parent.parent.parent.parent.isGrabbed
                                            text: "↑↓"
                                            font.pixelSize: 12
                                            font.weight: Font.Bold
                                            color: Theme.primary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        DIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: parent.parent.parent.parent.parent.isFilterHiddenRow ? "visibility_off" : "visibility"
                                            size: 18
                                            color: parent.parent.parent.parent.parent.isFilterHiddenRow ? Theme.surfaceVariantText : Theme.primary
                                            MouseArea {
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.toggleFilterHidden(modelData.key)
                                            }
                                        }
                                    }

                                    DTextField {
                                        visible: modelData.kind === "text"
                                        anchors.fill: parent
                                        text: modelData.kind === "text" ? String(SettingsData[modelData.key] ?? "") : ""
                                        onTextChanged: {
                                            if (modelData.kind === "text" && activeFocus)
                                                SettingsData.set(modelData.key, text);
                                        }
                                    }

                                    // Official DToggle switch
                                    DToggle {
                                        visible: modelData.kind === "toggle"
                                        anchors.centerIn: parent
                                        hideText: true
                                        activeFocusOnTab: false
                                        checked: modelData.kind === "toggle" && Boolean(SettingsData[modelData.key])
                                        enabled: !parent.parent.parent.parent.isDisabled
                                        onToggled: value => {
                                            if (modelData.kind === "toggle" && !parent.parent.parent.parent.isDisabled)
                                                SettingsData.set(modelData.key, value);
                                        }
                                    }

                                    StyledText {
                                        id: valTxt
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: modelData.kind !== "toggle" && modelData.kind !== "action" && modelData.kind !== "text" && modelData.kind !== "order"
                                        text: modelData.kind === "defaultChoice"
                                            ? (String(SettingsData.defaultFilterFullscreen || "") === modelData.key ? "✓" : "")
                                            : (modelData.kind === "submenu"
                                                ? (modelData.key === "defaultFilter"
                                                    ? ((baseFilterOrderEntries.find(e => e.key === String(SettingsData.defaultFilterFullscreen || ""))?.label || I18n.tr("All Games")) + "  ›")
                                                    : "›")
                                                : (modelData.kind === "cycle"
                                                    ? ("‹  " + String(SettingsData[modelData.key] ?? "").replace(".png", "") + "  ›")
                                                    : (SettingsData[modelData.key] + (modelData.unit || ""))))
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.Bold
                                        color: Theme.primary
                                    }
                                }
                            }

                            DSlider {
                                visible: modelData.kind === "slider"
                                enabled: !parent.parent.isDisabled
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: Theme.spacingM
                                anchors.rightMargin: Theme.spacingM
                                anchors.bottomMargin: 22
                                height: 28
                                minimum: modelData.min ?? 0
                                maximum: modelData.max ?? 100
                                step: modelData.step ?? 1
                                value: modelData.kind === "slider" ? Number(SettingsData[modelData.key] ?? 0) : 0
                                showValue: false
                                onSliderValueChanged: newValue => {
                                    if (modelData.kind === "slider" && !parent.parent.isDisabled && Number(SettingsData[modelData.key]) !== newValue)
                                        SettingsData.set(modelData.key, newValue);
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: modelData.kind === "order" ? 36 : 0
                                anchors.rightMargin: modelData.kind === "order" ? 44 : 0
                                height: modelData.kind === "slider" ? 52 : parent.height
                                hoverEnabled: true
                                enabled: !parent.parent.isDisabled
                                cursorShape: Qt.PointingHandCursor
                                onEntered: if (!parent.parent.isDisabled && root.dragFilterFrom < 0) root.cursor = index
                                onClicked: {
                                    if (parent.parent.isDisabled) return;
                                    root.cursor = index;
                                    if (modelData.kind === "slider" || modelData.kind === "cycle")
                                        root.adjust(1);
                                    else
                                        root.activate();
                                }
                            }
                        }
                    }
                }
            }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: Theme.spacingXXS
                spacing: Theme.spacingM

                Row {
                    spacing: 4
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        radius: 9
                        color: Theme.withAlpha(Theme.surfaceText, 0.14)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.surfaceText, 0.35)
                        StyledText { anchors.centerIn: parent; text: "L"; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.surfaceText }
                    }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Move"); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                }

                Row {
                    spacing: Theme.spacingXS
                    PadButton { anchors.verticalCenter: parent.verticalCenter; button: "menu" }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.submenu === "filters" ? I18n.tr("Hide/Show") : I18n.tr("Reset")
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceVariantText
                    }
                }

                Row {
                    spacing: Theme.spacingXS
                    PadButton { anchors.verticalCenter: parent.verticalCenter; button: "accept" }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.submenu === "filters" ? (root.grabbedFilterIndex >= 0 ? I18n.tr("Drop") : I18n.tr("Pick up")) : I18n.tr("Select")
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceVariantText
                    }
                }

                Row {
                    spacing: Theme.spacingXS
                    PadButton { anchors.verticalCenter: parent.verticalCenter; button: "back" }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Back"); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                }
            }
        }
    }
}
