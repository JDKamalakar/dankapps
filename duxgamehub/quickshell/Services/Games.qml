pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.FileBrowser
import qs.Services

Singleton {
    id: root

    property var games: []
    property var running: ({})
    property bool loaded: false
    // Whether there is a Steam that games can be added to.
    property bool hasSteam: false
    property bool autoHideNonGames: true
    property double now: Date.now()
    // When each game was asked to quit. Some take seconds to save, or crash on the way out.
    property var stopAsked: ({})
    // Games whose prefix or runtime is currently being prepared on first launch.
    property var settingUp: ({})
    property double clock: 0
    readonly property int stopPatience: 6000
    // A fullscreen launcher keeps the focus on some compositors, so new windows get it handed over for a while.
    property double focusUntil: 0
    property double launchedAt: 0
    // The game the window was closed for, when it opens again.
    readonly property string selected: Quickshell.env("DGAMEHUB_SELECTED") ?? ""

    function find(id) {
        return games.find(game => game.id === id) ?? null;
    }

    readonly property var presetCollections: ["Completed", "100% Completion", "Playing", "On Hold", "Plan to Play"]
    readonly property var collections: [...new Set([].concat(...games.map(game => game.collections ?? [])))].sort((a, b) => a.localeCompare(b))
    readonly property var allCollections: {
        const seen = {};
        const out = [];
        for (const p of presetCollections) {
            seen[p.toLowerCase()] = true;
            out.push(p);
        }
        for (const c of collections) {
            if (!seen[c.toLowerCase()]) {
                seen[c.toLowerCase()] = true;
                out.push(c);
            }
        }
        return out;
    }

    function isPresetCollection(name) {
        const lower = (name || "").toLowerCase();
        return presetCollections.some(p => p.toLowerCase() === lower);
    }

    function isIn(game, collection) {
        return game?.collections?.includes(collection) === true;
    }

    function _patchGame(id, patch) {
        const idx = games.findIndex(g => g.id === id);
        if (idx < 0)
            return;
        const copy = games.slice();
        copy[idx] = Object.assign({}, copy[idx], patch);
        games = copy;
    }

    function toggleCollection(game, collection) {
        if (!game?.id)
            return;
        const current = find(game.id)?.collections ?? [];
        const next = current.includes(collection) ? current.filter(name => name !== collection) : [...current, collection];
        // Update UI immediately instead of waiting for disk write + full IPC broadcast.
        _patchGame(game.id, { "collections": next });
        call("games.setCollections", {
            "id": game.id,
            "names": next
        });
    }

    function deleteCollection(collection) {
        for (const g of games) {
            if (g.collections?.includes(collection)) {
                call("games.setCollections", {
                    "id": g.id,
                    "names": g.collections.filter(name => name !== collection)
                });
            }
        }
    }

    function setFavorite(game, favorite) {
        if (!game?.id)
            return;
        // Optimistic update so the heart fills instantly (0ms).
        _patchGame(game.id, { "favorite": !!favorite });
        call("games.favorite", {
            "id": game.id,
            "favorite": favorite
        });
    }

    function isWindows(game) {
        return game?.platform === "windows";
    }

    // The other launcher a game only starts through, or nothing.
    function launcherName(game) {
        return launcherNames[game?.launcher?.split(":")[0]] ?? "";
    }

    readonly property var launcherNames: ({
            "lutris": "Lutris",
            "steam": "Steam",
            "heroic": "Heroic"
        })

    function duration(seconds) {
        const minutes = Math.floor(seconds / 60);
        return minutes < 60 ? I18n.tr("%1 min").arg(minutes) : I18n.tr("%1 h %2 min").arg(Math.floor(minutes / 60)).arg(minutes % 60);
    }

    // Patches, Wine's settings and the like, which open windows of their own. Winetricks doesn't.
    readonly property bool toolOpen: Object.keys(running).some(id => id.startsWith("tool-") && !(Components.working && id === Components.toolId))

    function isRunning(id) {
        return running[id] !== undefined;
    }

    // Reports failures itself; callback only runs when the call worked, finished always.
    function call(method, params, callback, finished) {
        Backend.call(method, params, result => {
            finished?.();
            if (result.error) {
                ToastService.show(result.error, {
                    "duration": 6000
                });
                return;
            }
            callback?.(result);
        });
    }

    signal removeAsked(var game)
    signal systemAsked
    signal metadataRefreshStarted

    function launch(game, makeExecutable) {
        if (find(game.id)?.gone) {
            ToastService.show(game.launcher ? I18n.tr("%1 is not installed in %2 any more").arg(game.name).arg(launcherName(game)) : I18n.tr("%1 is not where it was").arg(game.name), {
                "duration": 6000,
                "actionLabel": I18n.tr("Uninstall"),
                "action": () => root.removeAsked(game)
            });
            return;
        }
        launchedAt = Date.now();
        call("games.launch", {
            "id": game.id,
            "makeExecutable": makeExecutable === true
        }, result => {
            if (result.missing32)
                ToastService.show(I18n.tr("%1 is a 32-bit game, and the 32-bit graphics drivers are missing").arg(game.name), {
                    "duration": 8000,
                    "actionLabel": I18n.tr("Settings"),
                    "action": () => root.systemAsked()
                });
            if (!result.needsExecutable) {
                focusUntil = Date.now() + 120000;
                if (result.settingUp) {
                    const msg = game.steamRuntime && !root.isWindows(game) ? I18n.tr("Getting runtime…") : I18n.tr("Setting up prefix…");
                    root.settingUp = Object.assign({}, root.settingUp, {
                        [game.id]: msg
                    });
                    settingUpTimer.restart();
                }
                return;
            }
            ToastService.show(I18n.tr("%1 is not marked as executable").arg(game.name), {
                "actionLabel": I18n.tr("Allow and play"),
                "action": () => root.launch(game, true)
            });
        });
    }

    function canForce(id) {
        return stopAsked[id] !== undefined && clock - stopAsked[id] > stopPatience;
    }

    function isStopping(id) {
        return stopAsked[id] !== undefined && !canForce(id);
    }

    function stop(game, force) {
        clock = Date.now();
        stopAsked = Object.assign({}, stopAsked, {
            [game.id]: clock
        });
        call("games.stop", {
            "id": game.id,
            "force": force === true
        });
    }

    function toggle(game) {
        if (!isRunning(game.id))
            launch(game);
        else if (!isStopping(game.id))
            stop(game, canForce(game.id));
    }

    Timer {
        interval: 500
        repeat: true
        running: Object.keys(root.stopAsked).length > 0
        onTriggered: root.clock = Date.now()
    }

    Timer {
        id: settingUpTimer
        interval: 8000
        repeat: false
        onTriggered: {
            if (Object.keys(root.settingUp).length > 0)
                root.settingUp = ({});
        }
    }

    Connections {
        target: ToplevelManager.toplevels

        function onObjectInsertedPost(toplevel) {
            if (Object.keys(root.settingUp).length > 0)
                root.settingUp = ({});
            if (Date.now() > root.focusUntil || Object.keys(root.running).length === 0)
                return;
            handover.toplevel = toplevel;
            handover.restart();
        }
    }

    Timer {
        id: handover

        property var toplevel: null

        interval: 80
        onTriggered: {
            // Only from our own window: whoever moved on to something else is left alone.
            if (toplevel && ToplevelManager.activeToplevel?.appId === "dev.duxlabs.duxgamehub" && toplevel !== ToplevelManager.activeToplevel) {
                toplevel.activate();
                if (Object.keys(root.settingUp).length > 0)
                    root.settingUp = ({});
            }
            toplevel = null;
        }
    }

    // Wine's own settings when there is no path.
    function runTool(game, path) {
        call("games.tool", {
            "id": game.id,
            "path": path || ""
        }, result => {
            if (result.settingUp)
                ToastService.show(I18n.tr("Setting up the prefix for %1. This takes longer the first time.").arg(game.name), {
                    "duration": 6000
                });
        });
    }

    function pickTool(game) {
        call("dialog.open", {
            "title": I18n.tr("Choose what to run"),
            "dir": game.dir
        }, result => {
            if (result.path)
                runTool(game, result.path);
        });
    }

    signal steamCloseNeeded(var game, bool listed)

    // Steam only takes over the change while it is closed.
    function setInSteam(game, listed, closeSteam) {
        if (closeSteam)
            ToastService.show(I18n.tr("Restarting Steam…"), {
                "duration": 6000
            });
        call(listed ? "steam.add" : "steam.remove", {
            "id": game.id,
            "closeSteam": closeSteam === true
        }, result => {
            if (result.steamOpen)
                steamCloseNeeded(game, listed);
            else
                ToastService.info(listed ? I18n.tr("%1 is up to date in Steam").arg(game.name) : I18n.tr("%1 is no longer in Steam").arg(game.name));
        });
    }

    function setHidden(game, hidden) {
        call("games.hide", {
            "id": game.id,
            "hidden": hidden
        }, () => ToastService.info(hidden ? I18n.tr("%1 is hidden").arg(game.name) : I18n.tr("%1 is back in the library").arg(game.name)));
    }

    function playtime(game) {
        if ((game.playtime || 0) < 60)
            return game.lastPlayed ? I18n.tr("Under a minute") : I18n.tr("Not played yet");
        return duration(game.playtime);
    }

    // A time of day in the time format of the settings.
    // The patterns of the date and time formats in the settings. Language default and relative are left out.
    readonly property var datePatterns: ({
            "dmy": "dd/MM/yyyy",
            "mdy": "MM/dd/yyyy",
            "iso": "yyyy-MM-dd",
            "isoSeconds": "yyyy-MM-dd",
            "dMonY": "d MMM yyyy",
            "monDY": "MMM d, yyyy"
        })
    readonly property var timePatterns: ({
            "24h": "HH:mm",
            "12h": "h:mm AP",
            "24hSeconds": "HH:mm:ss",
            "12hSeconds": "h:mm:ss AP"
        })

    // A time of day in the time format of the settings.
    function time(date) {
        date = new Date(date);
        const pattern = timePatterns[SettingsData.clockFormat];
        return pattern ? date.toLocaleTimeString(Qt.locale(), pattern) : date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
    }

    // A day in the date format of the settings.
    function day(date) {
        date = new Date(date);
        const format = SettingsData.dateFormat;
        const days = format === "relative" ? FileFormat.daysBefore(date, new Date(now)) : -1;
        switch (true) {
        case datePatterns[format] !== undefined:
            return date.toLocaleDateString(Qt.locale(), datePatterns[format]);
        case days === 0:
            return I18n.tr("Today");
        case days === 1:
            return I18n.tr("Yesterday");
        case days > 1 && days < 7:
            return date.toLocaleDateString(Qt.locale(), "dddd");
        }
        return date.toLocaleDateString(Qt.locale(), Locale.ShortFormat);
    }

    // A day and time in the formats of the settings. ISO dates go with 24-hour times.
    function dateTime(date) {
        date = new Date(date);
        switch (SettingsData.dateFormat) {
        case "iso":
            return Qt.formatDateTime(date, "yyyy-MM-dd HH:mm");
        case "isoSeconds":
            return Qt.formatDateTime(date, "yyyy-MM-dd HH:mm:ss");
        }
        return I18n.tr("%1, %2", "a day and a time of day").arg(day(date)).arg(time(date));
    }

    function lastPlayed(game) {
        return game.lastPlayed ? dateTime(game.lastPlayed * 1000) : I18n.tr("Never");
    }

    function summary(game) {
        return game.lastPlayed ? I18n.tr("%1 played · %2").arg(playtime(game)).arg(lastPlayed(game)) : playtime(game);
    }

    function formatSize(bytes) {
        if (!bytes || bytes <= 0)
            return "";
        const gb = bytes / (1024 * 1024 * 1024);
        if (gb >= 1)
            return gb.toFixed(gb >= 100 ? 0 : 1) + " GB";
        const mb = bytes / (1024 * 1024);
        return Math.max(1, Math.round(mb)) + " MB";
    }

    function sizeLabel(game) {
        if (!game)
            return "";
        if (!game.gone && game.sizeBytes > 0)
            return formatSize(game.sizeBytes);
        if (game.gone && game.requiredSize > 0)
            return formatSize(game.requiredSize);
        if (game.sizeBytes > 0)
            return formatSize(game.sizeBytes);
        if (game.requiredSize > 0)
            return formatSize(game.requiredSize);
        return "";
    }

    function sizeTitle(game) {
        if (!game)
            return I18n.tr("Size");
        if (!game.gone && game.sizeBytes > 0)
            return I18n.tr("Disk Size");
        return I18n.tr("Required Size");
    }

    function install(game, dlcs) {
        if (!game?.id)
            return;
        const payload = { "id": game.id };
        if (dlcs && dlcs.length > 0)
            payload.dlcs = dlcs;
        Backend.call("games.install", payload, res => {
            if (res && res.error) {
                ToastService.showError(String(res.error));
            } else {
                const suffix = (dlcs && dlcs.length > 0) ? " (+ " + dlcs.length + " DLC)" : "";
                ToastService.show(I18n.tr("Installing %1%2 in the background…").arg(game.name).arg(suffix), {
                    "duration": 4500
                });
            }
        });
    }

    function refreshMetadata(game) {
        if (!game?.id)
            return;
        root.metadataRefreshStarted();
        Backend.call("games.fetchDetails", {
            "id": game.id,
            "force": true
        }, res => {
            if (res && res.error)
                ToastService.showError(String(res.error));
            else
                ToastService.showInfo(I18n.tr("Refreshing metadata for %1…").arg(game.name));
        });
    }

    function uninstall(game) {
        if (!game?.id)
            return;
        Backend.call("games.uninstall", { "id": game.id }, res => {
            if (res && res.error)
                ToastService.showError(String(res.error));
            else
                ToastService.showInfo(I18n.tr("Uninstalled %1").arg(game.name));
        });
    }

    Component.onCompleted: {
        Backend.subscribe("games", state => {
            root.now = Date.now();
            root.games = state.games || [];
            root.running = state.running || {};
            root.hasSteam = state.steam === true;
            const asked = Object.assign({}, root.stopAsked);
            for (const id in asked) {
                if (root.running[id] === undefined)
                    delete asked[id];
            }
            root.stopAsked = asked;
            const prep = Object.assign({}, root.settingUp);
            for (const id in prep) {
                if (root.running[id] === undefined)
                    delete prep[id];
            }
            root.settingUp = prep;
            root.loaded = true;
        });
        Backend.call("games.nonGames", {}, res => {
            if (res && !res.error && res.enabled !== undefined)
                root.autoHideNonGames = res.enabled === true;
        });
    }
}
