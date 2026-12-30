pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Common as DC
import "SettingsDefaults.js" as Defaults

Singleton {
    id: root

    enum AnimationSpeed {
        None,
        Short,
        Medium,
        Long,
        Custom
    }

    enum TextRenderType {
        Qt,
        Native,
        Curve
    }

    enum TextRenderQuality {
        Default,
        Low,
        Normal,
        High,
        VeryHigh
    }

    property bool popoutElevationEnabled: true
    property bool scrollbarsEnabled: true
    property int textRenderType: SettingsData.TextRenderType.Qt
    property int textRenderQuality: SettingsData.TextRenderQuality.Default
    property bool blurBorderEnabled: true
    property real blurBorderOpacity: 0.35
    property real blurLayerOutlineOpacity: 0
    property string blurBorderColor: "outline"
    property string blurBorderCustomColor: "#ffffff"
    property string activeSettingsSearch: ""

    property alias themeMode: adapter.themeMode
    property alias colorSource: adapter.colorSource
    property alias presetTheme: adapter.presetTheme
    property alias customThemeFile: adapter.customThemeFile
    // These follow Dux Shell, which has the same ones, until they are changed here.
    readonly property var shellKeys: ["radiusStrength", "density", "motionDuration", "reduceMotion", "springBounce", "enableRippleEffects", "dateFormat", "clockFormat"]
    property var shellValues: ({})
    property int radiusStrength: follows("radiusStrength") ? shellValues.radiusStrength : adapter.radiusStrength
    onRadiusStrengthChanged: _syncWriteIfLocal("radiusStrength", radiusStrength)
    property string density: follows("density") ? shellValues.density : adapter.density
    onDensityChanged: _syncWriteIfLocal("density", density)
    readonly property string dateFormat: follows("dateFormat") ? shellValues.dateFormat : adapter.dateFormat
    readonly property string clockFormat: follows("clockFormat") ? shellValues.clockFormat : adapter.clockFormat
    property int motionDuration: follows("motionDuration") ? shellValues.motionDuration : adapter.motionDuration
    onMotionDurationChanged: _syncWriteIfLocal("motionDuration", motionDuration)
    property bool reduceMotion: follows("reduceMotion") ? shellValues.reduceMotion : adapter.reduceMotion
    onReduceMotionChanged: _syncWriteIfLocal("reduceMotion", reduceMotion)
    property int springBounce: follows("springBounce") ? shellValues.springBounce : adapter.springBounce
    onSpringBounceChanged: _syncWriteIfLocal("springBounce", springBounce)
    property bool enableRippleEffects: follows("enableRippleEffects") ? shellValues.enableRippleEffects : adapter.enableRippleEffects
    onEnableRippleEffectsChanged: _syncWriteIfLocal("enableRippleEffects", enableRippleEffects)
    property alias animationDuration: adapter.animationDuration
    property alias fontSource: adapter.fontSource
    property alias fontFamily: adapter.fontFamily
    property alias monoFontFamily: adapter.monoFontFamily
    property alias displayFontFamily: adapter.displayFontFamily
    property alias fontWeight: adapter.fontWeight
    property alias fontScale: adapter.fontScale
    property alias focusRingEnabled: adapter.focusRingEnabled
    property alias focusRingWidth: adapter.focusRingWidth
    property alias focusRingColor: adapter.focusRingColor
    property alias titleBar: adapter.titleBar
    property alias windowLayout: adapter.windowLayout
    property bool shellTitleBars: true
    property bool shellFound: false
    property alias windowTitleBars: adapter.windowTitleBars
    onWindowTitleBarsChanged: {
        if (!_syncingShared) {
            adapter.titleBar = windowTitleBars ? "show" : "hide";
            _pushLocalToShared();
        }
    }
    property alias floatingWindowTransparency: adapter.floatingWindowTransparency
    property alias floatingWindowForegroundLayers: adapter.floatingWindowForegroundLayers
    property alias floatingWindowForegroundTransparency: adapter.floatingWindowForegroundTransparency
    property alias blurEnabled: adapter.blurEnabled
    property alias settingsItemSeparation: adapter.settingsItemSeparation
    property alias sidebarCentered: adapter.sidebarCentered
    property alias sidebarStyle: adapter.sidebarStyle
    property alias sidebarFloating: adapter.sidebarFloating
    property alias sidebarAutoHideMs: adapter.sidebarAutoHideMs
    property alias gamesFolders: adapter.gamesFolders
    // Where new things go. Empty is the usual place.
    property alias installDir: adapter.installDir
    property alias prefixesDir: adapter.prefixesDir
    property alias runnersDir: adapter.runnersDir
    readonly property string usualInstallDir: gamesFolders[0] ?? Paths.strip(Paths.home) + "/Games"
    property alias coverWidth: adapter.coverWidth
    property alias carouselDimming: adapter.carouselDimming
    property alias popupBackdropDim: adapter.popupBackdropDim
    property alias carouselUnfocusedDim: adapter.carouselUnfocusedDim
    property alias sortBy: adapter.sortBy
    property alias viewMode: adapter.viewMode
    property alias detailViewMode: adapter.detailViewMode
    property alias showInstalledFilter: adapter.showInstalledFilter
    property alias showPlatformFilters: adapter.showPlatformFilters
    property alias showCollectionFilters: adapter.showCollectionFilters
    property alias showDlc: adapter.showDlc
    property alias showHomeFilter: adapter.showHomeFilter
    property alias showStoreLogo: adapter.showStoreLogo
    property alias showCarouselPlaytime: adapter.showCarouselPlaytime
    property alias showCarouselLastPlayed: adapter.showCarouselLastPlayed
    property alias showCarouselTags: adapter.showCarouselTags
    property alias uiSoundsEnabled: adapter.uiSoundsEnabled
    property alias soundNav: adapter.soundNav
    property alias soundBgMusic: adapter.soundBgMusic
    property alias soundFullscreenTunes: adapter.soundFullscreenTunes
    property alias soundNotifications: adapter.soundNotifications
    property alias soundEnterExit: adapter.soundEnterExit
    property alias soundIntroVideo: adapter.soundIntroVideo
    property alias soundTrailers: adapter.soundTrailers
    property alias soundGameTunes: adapter.soundGameTunes
    property alias filterOrder: adapter.filterOrder
    property alias hiddenFilters: adapter.hiddenFilters
    property alias collectionIconsJson: adapter.collectionIconsJson
    property alias defaultFilterDesktop: adapter.defaultFilterDesktop
    property alias defaultFilterFullscreen: adapter.defaultFilterFullscreen
    readonly property var collectionIcons: {
        try {
            const parsed = JSON.parse(collectionIconsJson || "{}");
            return (parsed && typeof parsed === "object") ? parsed : ({});
        } catch (e) {
            return ({});
        }
    }
    function collectionIcon(name) {
        if (collectionIcons[name])
            return collectionIcons[name];
        switch (name) {
        case "Completed": return "check_circle";
        case "100% Completion": return "trophy";
        case "Playing": return "play_circle";
        case "On Hold": return "pause_circle";
        case "Plan to Play": return "schedule";
        default: return "folder";
        }
    }
    function setCollectionIcon(name, icon) {
        const next = Object.assign({}, collectionIcons);
        next[name] = icon;
        adapter.collectionIconsJson = JSON.stringify(next);
    }
    property alias startFullscreen: adapter.startFullscreen
    property alias profileName: adapter.profileName
    property alias profileBadge: adapter.profileBadge
    property alias profileAvatar: adapter.profileAvatar
    property alias profileBanner: adapter.profileBanner
    property alias showFullscreenClock: adapter.showFullscreenClock
    property alias fullscreenClockSeconds: adapter.fullscreenClockSeconds
    property alias fsCornerRadius: adapter.fsCornerRadius
    property alias fsCoverRadius: adapter.fsCoverRadius
    property alias fsCoverSize: adapter.fsCoverSize
    property alias fsUiTransparency: adapter.fsUiTransparency
    property alias solarisDetailPanel: adapter.solarisDetailPanel
    property alias trayIcon: adapter.trayIcon
    property alias onLaunch: adapter.onLaunch
    property alias reopenAfterGame: adapter.reopenAfterGame
    property alias saveLogs: adapter.saveLogs
    property alias runnersInstalledOnly: adapter.runnersInstalledOnly
    property alias backUpSaves: adapter.backUpSaves
    property alias savesKept: adapter.savesKept
    property alias autoBackup: adapter.autoBackup
    property alias autoBackupParts: adapter.autoBackupParts
    property alias backupFrequency: adapter.backupFrequency
    property alias backupsKept: adapter.backupsKept
    property alias backupFolder: adapter.backupFolder
    property alias gamepad: adapter.gamepad
    property alias windowWidth: adapter.windowWidth
    property alias windowHeight: adapter.windowHeight
    property alias windowMaximized: adapter.windowMaximized
    property alias runnerUpdates: adapter.runnerUpdates

    // Original DUX Game Hub metadata enrichment & Steam Web API settings
    property alias enrichmentEnabled: adapter.enrichmentEnabled
    property alias enrichmentPriority: adapter.enrichmentPriority
    property alias rawgApiKey: adapter.rawgApiKey
    property alias steamApiKey: adapter.steamApiKey
    property alias steamId64: adapter.steamId64

    readonly property string sharedConfigDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg !== "") ? xdg : Quickshell.env("HOME") + "/.config";
        return base + "/DUX_Apps-JDK";
    }
    readonly property string sharedSettingsPath: sharedConfigDir + "/shared-appearance.json"
    property bool _syncingShared: false

    readonly property var _sharedKeys: [
        "themeMode", "colorSource", "presetTheme", "customThemeFile",
        "radiusStrength", "animationDuration", "reduceMotion", "springBounce",
        "enableRippleEffects", "density", "motionDuration", "fontSource",
        "fontFamily", "monoFontFamily", "displayFontFamily", "windowTitleBars",
        "windowLayout", "floatingWindowTransparency", "floatingWindowForegroundLayers",
        "floatingWindowForegroundTransparency", "blurEnabled",
        "settingsItemSeparation", "fontWeight", "fontScale",
        "focusRingEnabled", "focusRingWidth", "focusRingColor",
        "sidebarCentered", "sidebarStyle", "sidebarFloating", "sidebarAutoHideMs"
    ]

    function _syncWriteIfLocal(key, val) {
        if (_syncingShared || !store.loaded || !sharedFile._loaded)
            return;
        if (follows(key) && shellValues[key] === val)
            return;
        if (adapter[key] === val)
            return;
        adapter[key] = val;
        if (shellKeys.includes(key) && !adapter.setHere.includes(key))
            adapter.setHere = [...adapter.setHere, key];
        store.save();
        _pushLocalToShared();
    }

    function _applySharedToLocal() {
        if (!sharedFile._loaded)
            return;
        _syncingShared = true;
        for (let i = 0; i < _sharedKeys.length; i++) {
            const k = _sharedKeys[i];
            if (sharedAdapter[k] !== undefined && adapter[k] !== sharedAdapter[k]) {
                adapter[k] = sharedAdapter[k];
                if (shellKeys.includes(k)) {
                    if (!adapter.setHere.includes(k))
                        adapter.setHere = [...adapter.setHere, k];
                    root[k] = sharedAdapter[k];
                }
                if (k === "windowTitleBars")
                    adapter.titleBar = sharedAdapter[k] ? "show" : "hide";
            }
        }
        _syncingShared = false;
        if (store.loaded)
            store.save();
    }

    function _pushLocalToShared() {
        if (_syncingShared || !store.loaded || !sharedFile._loaded)
            return;
        let changed = false;
        _syncingShared = true;
        for (let i = 0; i < _sharedKeys.length; i++) {
            const k = _sharedKeys[i];
            if (adapter[k] !== undefined && sharedAdapter[k] !== adapter[k]) {
                sharedAdapter[k] = adapter[k];
                changed = true;
            }
        }
        _syncingShared = false;
        if (changed) {
            sharedFile._selfWrite = true;
            sharedFile.writeAdapter();
        }
    }

    function hasDefault(key) {
        return key in Defaults.DEFAULTS;
    }

    function hasSetting(key) {
        return key in Defaults.DEFAULTS;
    }

    function follows(key) {
        return key in shellValues && !adapter.setHere.includes(key);
    }

    function set(key, value) {
        if (!shellKeys.includes(key)) {
            root[key] = value;
            return;
        }
        adapter[key] = value;
        if (!adapter.setHere.includes(key))
            adapter.setHere = [...adapter.setHere, key];
    }

    function isDefault(keys) {
        const list = Array.isArray(keys) ? keys : [keys];
        return list.every(key => shellKeys.includes(key) ? !adapter.setHere.includes(key) && (shellFound || adapter[key] === Defaults.DEFAULTS[key]) : root[key] === Defaults.DEFAULTS[key]);
    }

    function resetToDefault(keys) {
        for (const key of keys) {
            if (shellKeys.includes(key)) {
                adapter[key] = Defaults.DEFAULTS[key];
                adapter.setHere = adapter.setHere.filter(other => other !== key);
            } else {
                root[key] = Defaults.DEFAULTS[key];
            }
        }
    }

    function shellValuesOf(settings) {
        const fits = {
            "radiusStrength": value => Number.isInteger(value) && value >= 0 && value <= 100,
            "density": value => ["spacious", "comfortable", "compact", "dense"].includes(value),
            "dateFormat": value => ["locale", "relative", "dmy", "mdy", "iso", "isoSeconds", "dMonY", "monDY"].includes(value),
            "clockFormat": value => ["auto", "24h", "12h", "24hSeconds", "12hSeconds"].includes(value),
            "motionDuration": value => Number.isInteger(value) && value >= -1 && value <= 4,
            "reduceMotion": value => typeof value === "boolean",
            "springBounce": value => Number.isInteger(value) && value >= 0 && value <= 2,
            "enableRippleEffects": value => typeof value === "boolean"
        };
        const values = {};
        for (const key of shellKeys) {
            if (fits[key](settings[key]))
                values[key] = settings[key];
        }
        return values;
    }

    function addGamesFolder(path) {
        if (!gamesFolders.includes(path))
            gamesFolders = [...gamesFolders, path];
    }

    function removeGamesFolder(path) {
        gamesFolders = gamesFolders.filter(folder => folder !== path);
    }

    function save() {
        store.flush();
    }

    Component.onCompleted: {
        Paths.mkdir(sharedConfigDir);
        store.read();
    }
    Component.onDestruction: store.flush()

    FileView {
        id: shellSettings

        property bool legacy: false

        path: legacy ? Paths.legacyShellSettings : Paths.shellSettings
        blockLoading: true
        watchChanges: true
        printErrors: false

        onLoaded: {
            try {
                const settings = JSON.parse(text());
                root.shellTitleBars = settings.floatingWindowTitleBars !== false;
                root.shellValues = root.shellValuesOf(settings);
                root.shellFound = true;
            } catch (e) {
            }
        }
        onLoadFailed: {
            if (!legacy) {
                legacy = true;
                return;
            }
            root.shellTitleBars = true;
            root.shellValues = {};
            root.shellFound = false;
        }
        onFileChanged: reload()
    }

    JsonStore {
        id: store

        name: "settings"
        path: Paths.configDir + "/ui-settings.json"
        watchChanges: true

        onWritten: root._pushLocalToShared()

        onLoadedChanged: {
            if (adapter.gamesFolder !== "") {
                root.addGamesFolder(adapter.gamesFolder);
                adapter.gamesFolder = "";
            }
            if (loaded && sharedFile._loaded)
                root._applySharedToLocal();
        }

        adapter: JsonAdapter {
            id: adapter
            property string themeMode: "auto"
            property string colorSource: "auto"
            property string presetTheme: "blue"
            property string customThemeFile: ""
            property int radiusStrength: 50
            property string density: "spacious"
            property string dateFormat: "locale"
            property string clockFormat: "auto"
            property int motionDuration: 2
            property int animationDuration: 250
            property bool reduceMotion: false
            property int springBounce: 0
            property bool enableRippleEffects: true
            property string fontSource: "auto"
            property string fontFamily: ""
            property string monoFontFamily: ""
            property string displayFontFamily: ""
            property int fontWeight: 400
            property real fontScale: 1.0
            property bool focusRingEnabled: true
            property real focusRingWidth: 1.5
            property string focusRingColor: "primary"
            property string titleBar: "hide"
            property bool windowTitleBars: false
            property string windowLayout: "handle"
            property list<string> setHere: []
            property real floatingWindowTransparency: 0.5
            property bool floatingWindowForegroundLayers: true
            property real floatingWindowForegroundTransparency: 0.5
            property bool blurEnabled: true
            property bool settingsItemSeparation: true
            property bool sidebarCentered: false
            property string sidebarStyle: "icons_only"
            property bool sidebarFloating: false
            property int sidebarAutoHideMs: 1500
            property list<string> gamesFolders: []
            property string gamesFolder: ""
            property string installDir: ""
            property string prefixesDir: ""
            property string runnersDir: ""
            property int coverWidth: 180
            property int carouselDimming: 40
            property int popupBackdropDim: 30
            property int carouselUnfocusedDim: 15
            property string sortBy: "name"
            property string viewMode: "cover"
            property string detailViewMode: "sidebar"
            property bool showInstalledFilter: true
            property bool showPlatformFilters: true
            property bool showCollectionFilters: true
            property bool showDlc: true
            property bool showHomeFilter: true
            property bool showStoreLogo: true
            property bool showCarouselPlaytime: true
            property bool showCarouselLastPlayed: true
            property bool showCarouselTags: true
            property bool uiSoundsEnabled: true
            property bool soundNav: true
            property bool soundBgMusic: true
            property bool soundFullscreenTunes: true
            property bool soundNotifications: true
            property bool soundEnterExit: true
            property bool soundIntroVideo: true
            property bool soundTrailers: true
            property bool soundGameTunes: true
            property list<string> filterOrder: [
                "in:On Hold",
                "in:Plan to Play",
                "in:100% Completion",
                "in:Completed",
                "in:Playing",
                "wrapped",
                "",
                "installed",
                "favorites",
                "store:steam",
                "store:epic",
                "store:ubisoft",
                "store:gog",
                "store:amazon",
                "store:psn",
                "store:ea",
                "store:battlenet",
                "store:itchio",
                "store:zoom",
                "store:humble",
                "hidden"
            ]
            property list<string> hiddenFilters: ["in:On Hold"]
            property string collectionIconsJson: "{\"Completed\":\"bolt\"}"
            property string defaultFilterDesktop: "installed"
            property string defaultFilterFullscreen: "wrapped"
            property bool startFullscreen: true
            property string profileName: "Player"
            property string profileBadge: "PRO"
            property string profileAvatar: "01.png"
            property string profileBanner: "01.png"
            property bool showFullscreenClock: true
            property bool fullscreenClockSeconds: true
            property int fsCornerRadius: 16
            property int fsCoverRadius: 14
            property int fsCoverSize: 210
            property int fsUiTransparency: 65
            property bool solarisDetailPanel: true
            property string trayIcon: "playing"
            property string onLaunch: "stay"
            property bool reopenAfterGame: true
            property bool saveLogs: true
            property bool runnersInstalledOnly: false
            property bool backUpSaves: true
            property int savesKept: 5
            property bool autoBackup: true
            property string autoBackupParts: "everything"
            property string backupFrequency: "weekly"
            property int backupsKept: 5
            property string backupFolder: ""
            property bool gamepad: true
            property int windowWidth: 1080
            property int windowHeight: 720
            property bool windowMaximized: true
            property bool runnerUpdates: true
            // Original DUX Game Hub metadata enrichment & Steam Web API settings
            property bool enrichmentEnabled: true
            property string enrichmentPriority: "psn"
            property string rawgApiKey: ""
            property string steamApiKey: ""
            property string steamId64: ""
        }
    }

    FileView {
        id: sharedFile
        path: root.sharedSettingsPath
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false

        property bool _loaded: false
        property bool _selfWrite: false

        onLoaded: {
            _loaded = true;
            root._applySharedToLocal();
        }
        onLoadFailed: {
            _loaded = true;
            root._pushLocalToShared();
        }
        onFileChanged: {
            if (_selfWrite) {
                _selfWrite = false;
                return;
            }
            reload();
        }

        JsonAdapter {
            id: sharedAdapter
            property string themeMode: "auto"
            property string colorSource: "auto"
            property string presetTheme: "blue"
            property string customThemeFile: ""
            property int radiusStrength: 50
            property int animationDuration: 250
            property bool reduceMotion: false
            property int springBounce: 0
            property bool enableRippleEffects: true
            property string density: "spacious"
            property int motionDuration: 2
            property string fontSource: "auto"
            property string fontFamily: ""
            property string monoFontFamily: ""
            property string displayFontFamily: ""
            property bool windowTitleBars: false
            property string windowLayout: "handle"
            property real floatingWindowTransparency: 0.5
            property bool floatingWindowForegroundLayers: true
            property real floatingWindowForegroundTransparency: 0.5
            property bool blurEnabled: true
            property bool settingsItemSeparation: true
            property int fontWeight: 400
            property real fontScale: 1.0
            property bool focusRingEnabled: true
            property real focusRingWidth: 1.5
            property string focusRingColor: "primary"
            property bool sidebarCentered: false
            property string sidebarStyle: "icons_only"
            property bool sidebarFloating: false
            property int sidebarAutoHideMs: 1500
        }
    }
}
