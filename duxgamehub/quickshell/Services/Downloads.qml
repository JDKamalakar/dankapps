pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services

Singleton {
    id: root

    property var _backendList: []
    readonly property var _artworkEntry: Artwork.busy ? ({
            "name": I18n.tr("Artwork"),
            "stage": "download",
            "done": Artwork.done,
            "total": Artwork.total,
            "speed": 0,
            "kind": "artwork"
        }) : null
    readonly property var list: _artworkEntry ? _backendList.concat([_artworkEntry]) : _backendList
    // Only changes when a download comes or goes, so that rows made from it live through the progress.
    property var _backendNames: []
    readonly property var names: _artworkEntry ? _backendNames.concat([_artworkEntry.name]) : _backendNames
    readonly property var working: list.filter(download => isWorking(download))
    readonly property var primary: working[0] ?? list[0] ?? null
    readonly property real progress: {
        const total = list.reduce((sum, download) => sum + (download.total > 0 ? download.total : 0), 0);
        return total > 0 ? list.reduce((sum, download) => sum + download.done, 0) / total : 0;
    }

    function find(name) {
        return list.find(download => download.name === name) ?? null;
    }

    function isWorking(download) {
        return ["download", "unpack", "setup"].includes(download?.stage);
    }

    function start(name) {
        Games.call("runners.install", {
            "name": name
        });
    }

    function pause(name) {
        Games.call("runners.pause", {
            "name": name
        });
    }

    function cancel(name) {
        Games.call("runners.cancel", {
            "name": name
        });
    }

    function size(bytes) {
        if (bytes >= 1e9)
            return I18n.tr("%1 GB").arg((bytes / 1e9).toFixed(1));
        if (bytes >= 1e6)
            return I18n.tr("%1 MB").arg((bytes / 1e6).toFixed(bytes >= 1e7 ? 0 : 1));
        if (bytes >= 1e3)
            return I18n.tr("%1 KB").arg(Math.round(bytes / 1e3));
        return I18n.tr("%1 B").arg(Math.max(0, Math.round(bytes || 0)));
    }

    function timeLeft(download) {
        const minutes = Math.ceil((download.total - download.done) / download.speed / 60);
        return minutes < 60 ? I18n.tr("%1 min left").arg(minutes) : I18n.tr("%1 h %2 min left").arg(Math.floor(minutes / 60)).arg(minutes % 60);
    }

    function status(download) {
        if (!download)
            return "";
        if (["artwork", "metadata", "sizes", "achievements", "hltb", "ratings"].includes(download.kind))
            return download.total > 0 ? I18n.tr("%1 of %2").arg(download.done).arg(download.total) : I18n.tr("Searching…");
        if (download.kind === "tunes")
            return download.total > 1 ? I18n.tr("%1 of %2").arg(download.done).arg(download.total) : I18n.tr("Downloading soundtrack…");
        if (download.kind === "game" && download.total === 100 && download.stage === "download") {
            const pct = Math.max(0, Math.min(100, Math.round(download.done || 0)));
            const prog = pct > 0 ? (pct + "%") : I18n.tr("Downloading…");
            return download.store ? (download.store + " · " + prog) : prog;
        }
        const hasTotal = download.total > 0;
        const amount = hasTotal ? I18n.tr("%1 of %2").arg(size(download.done)).arg(size(download.total)) : size(download.done);
        const prefix = download.store ? (download.store + " · ") : "";
        switch (download.stage) {
        case "download":
            if (download.speed > 0 && hasTotal)
                return prefix + [amount, I18n.tr("%1 MB/s").arg((download.speed / 1e6).toFixed(1)), timeLeft(download)].join(" · ");
            if (download.speed > 0)
                return prefix + [amount, I18n.tr("%1 MB/s").arg((download.speed / 1e6).toFixed(1))].join(" · ");
            return prefix + amount;
        case "paused":
            return prefix + I18n.tr("Paused") + " · " + amount;
        case "failed":
            return prefix + download.error;
        case "unpack":
            return I18n.tr("Unpacking…");
        case "cancel":
            return I18n.tr("Cancelling…");
        default:
            return I18n.tr("Getting the Steam runtime…");
        }
    }

    Component.onCompleted: Backend.subscribe("downloads", state => {
        const isWorkerKind = d => ["metadata", "sizes", "achievements", "hltb", "ratings", "tunes", "artwork"].includes(d?.kind);
        const failed = state.downloads.find(download => download.stage === "failed" && root.isWorking(root.find(download.name)) && !isWorkerKind(download));
        const next = state.downloads.map(download => download.name);
        const addedReal = state.downloads.some(d => !root._backendNames.includes(d.name) && !isWorkerKind(d));
        root._backendList = state.downloads;
        if (next.join("/") !== root._backendNames.join("/"))
            root._backendNames = next;
        if (failed) {
            SoundService.playNotify();
            ToastService.show(I18n.tr("%1: %2").arg(failed.name).arg(failed.error), {
                "duration": 6000
            });
        } else if (state.finished) {
            SoundService.playNotify();
            ToastService.info(I18n.tr("%1 is installed").arg(state.finished));
        } else if (addedReal) {
            SoundService.playNotify();
        }
    })
}
