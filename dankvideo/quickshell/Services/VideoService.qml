pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Common

Singleton {
    id: root

    property var fileList: []
    property int currentIndex: 0
    readonly property string currentFilePath: fileList.length > 0 && currentIndex >= 0 && currentIndex < fileList.length ? fileList[currentIndex] : ""
    readonly property string currentFileName: {
        if (!currentFilePath) return "";
        const parts = currentFilePath.split("/");
        return parts[parts.length - 1];
    }

    property var currentMeta: ({})
    property bool inspectorOpen: false
    property bool playlistDrawerOpen: false
    property bool folderPlayPromptOpen: false
    property bool subfolderPlaylistPromptOpen: false
    property string pendingSubfolderRootName: ""
    property var pendingSubfolderPlaylists: []
    property string pendingFolderPromptPath: ""
    property int pendingFolderVideoCount: 0
    property var pendingFolderAllVideos: []
    property bool settingsOpen: false
    property bool isFullscreen: Quickshell.env("DPLAY_FULLSCREEN") === "1"
    property bool uiLocked: false
    property string lastTrashedPath: ""

    // Playlist Controls & Skips
    property bool playlistShuffled: false
    property int playlistLoopMode: 0 // 0: off, 1: loop all, 2: loop one
    property string activePlaylistName: ""
    onPlaylistLoopModeChanged: _savePlaylistPlaybackState()
    onPlaylistShuffledChanged: _savePlaylistPlaybackState()
    function _savePlaylistPlaybackState() {
        if (!activePlaylistName) return;
        const all = Object.assign({}, SettingsData.playlistPlaybackStates || {});
        all[activePlaylistName] = { shuffled: playlistShuffled, loopMode: playlistLoopMode };
        SettingsData.playlistPlaybackStates = all;
    }
    property var playlistOriginalOrder: []
    property var skippedAlwaysList: [] // persistently or session skipped
    property var skippedOnceList: [] // skipped on next iteration

    // In-app Playlists
    property var selectedPaths: []
    readonly property bool selectionMode: selectedPaths.length > 0
    property var selectedPlaylists: []
    readonly property bool playlistSelectionMode: selectedPlaylists.length > 0

    function isPlaylistSelected(name) {
        return selectedPlaylists.indexOf(name) !== -1;
    }

    function toggleSelectPlaylist(name) {
        if (!name) return;
        const idx = selectedPlaylists.indexOf(name);
        const next = selectedPlaylists.slice();
        if (idx >= 0) next.splice(idx, 1);
        else next.push(name);
        selectedPlaylists = next;
    }

    function selectAllPlaylists(names) {
        selectedPlaylists = names ? names.slice() : [];
    }

    function clearPlaylistSelection() {
        selectedPlaylists = [];
    }

    function isSelected(path) {
        return selectedPaths.indexOf(path) !== -1;
    }

    function toggleSelect(path) {
        if (!path) return;
        const idx = selectedPaths.indexOf(path);
        const next = selectedPaths.slice();
        if (idx >= 0) {
            next.splice(idx, 1);
        } else {
            next.push(path);
        }
        selectedPaths = next;
    }

    function selectAll(paths) {
        selectedPaths = paths ? paths.slice() : [];
    }

    function clearSelection() {
        selectedPaths = [];
    }

    property var customPlaylists: ({})
    readonly property string customPlaylistsPath: (Quickshell.env("HOME") || "") + "/.config/dankvideo/playlists.json"

    readonly property var effectivePlaylist: {
        const thumbMap = {};
        const vids = (root.galleryData && root.galleryData.allVideos) ? root.galleryData.allVideos : [];
        for (let j = 0; j < vids.length; j++) {
            if (vids[j] && vids[j].path && vids[j].thumbnail) {
                thumbMap[vids[j].path] = vids[j].thumbnail;
            }
        }
        const list = [];
        for (let i = 0; i < root.fileList.length; i++) {
            const p = root.fileList[i];
            const name = p.split("/").pop();
            list.push({ path: p, fileName: name, thumbnail: thumbMap[p] || "" });
        }
        return list;
    }

    function isAlwaysSkipped(path) {
        return skippedAlwaysList.indexOf(path) !== -1;
    }

    function isSkippedOnce(path) {
        return skippedOnceList.indexOf(path) !== -1;
    }

    function toggleSkipAlways(path) {
        const list = skippedAlwaysList.slice();
        const idx = list.indexOf(path);
        if (idx !== -1) list.splice(idx, 1);
        else list.push(path);
        skippedAlwaysList = list;
    }

    function toggleSkipOnce(path) {
        const list = skippedOnceList.slice();
        const idx = list.indexOf(path);
        if (idx !== -1) list.splice(idx, 1);
        else list.push(path);
        skippedOnceList = list;
    }

    function toggleShufflePlaylist() {
        if (!playlistShuffled) {
            playlistOriginalOrder = root.fileList.slice();
            const curr = root.currentFilePath;
            const shuffled = root.fileList.slice();
            for (let i = shuffled.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                const temp = shuffled[i];
                shuffled[i] = shuffled[j];
                shuffled[j] = temp;
            }
            root.fileList = shuffled;
            root.currentIndex = Math.max(0, shuffled.indexOf(curr));
            playlistShuffled = true;
        } else {
            const curr = root.currentFilePath;
            if (playlistOriginalOrder.length > 0) {
                root.fileList = playlistOriginalOrder.slice();
                root.currentIndex = Math.max(0, root.fileList.indexOf(curr));
            }
            playlistShuffled = false;
        }
    }

    function cycleLoopMode() {
        playlistLoopMode = (playlistLoopMode + 1) % 3;
    }

    function sortPlaylistAlphabetically() {
        const curr = root.currentFilePath;
        const sorted = root.fileList.slice().sort((a, b) => {
            const nameA = a.split("/").pop().toLowerCase();
            const nameB = b.split("/").pop().toLowerCase();
            return nameA.localeCompare(nameB);
        });
        root.fileList = sorted;
        root.currentIndex = Math.max(0, sorted.indexOf(curr));
    }

    function playFromPlaylist(path) {
        const idx = root.fileList.indexOf(path);
        if (idx >= 0) {
            root.currentIndex = idx;
            root.isPlaying = true;
        }
    }

    function areAllPathsInCustomPlaylist(name, paths) {
        if (!name || !paths || paths.length === 0) return false;
        const list = customPlaylists[name] || [];
        for (let i = 0; i < paths.length; i++) {
            if (list.indexOf(paths[i]) === -1) return false;
        }
        return true;
    }

    function togglePathsInCustomPlaylist(name, paths) {
        if (!name || !paths || paths.length === 0) return;
        const next = Object.assign({}, customPlaylists);
        const list = (next[name] || []).slice();
        const allIn = areAllPathsInCustomPlaylist(name, paths);
        if (allIn) {
            next[name] = list.filter(p => paths.indexOf(p) === -1);
        } else {
            for (let i = 0; i < paths.length; i++) {
                if (list.indexOf(paths[i]) === -1) list.push(paths[i]);
            }
            next[name] = list;
        }
        customPlaylists = next;
        saveCustomPlaylists();
    }

    function createCustomPlaylist(name, filePaths) {
        if (!name) return;
        const pls = Object.assign({}, customPlaylists);
        pls[name] = Array.isArray(filePaths) ? filePaths : [];
        customPlaylists = pls;
        saveCustomPlaylists();
        showToast("Playlist created: " + name);
    }

    function deleteCustomPlaylist(name) {
        if (!name || !customPlaylists[name]) return;
        const pls = Object.assign({}, customPlaylists);
        delete pls[name];
        customPlaylists = pls;
        saveCustomPlaylists();
        const qa = (SettingsData.quickAccessPlaylists || []).filter(p => p !== name);
        SettingsData.quickAccessPlaylists = qa;
        showToast("Deleted playlist: " + name);
    }

    property var _originalPlaylistNames: ({})

    function getOriginalPlaylistName(name) {
        return _originalPlaylistNames[name] || name;
    }

    function renameCustomPlaylist(oldName, newName) {
        if (!oldName || !newName || oldName === newName || !customPlaylists[oldName]) return;
        const pls = Object.assign({}, customPlaylists);
        pls[newName] = pls[oldName];
        delete pls[oldName];
        customPlaylists = pls;
        saveCustomPlaylists();
        const qa = (SettingsData.quickAccessPlaylists || []).map(p => p === oldName ? newName : p);
        SettingsData.quickAccessPlaylists = qa;
        if (SettingsData.customPlaylistThumbnails && SettingsData.customPlaylistThumbnails[oldName]) {
            const thumbs = Object.assign({}, SettingsData.customPlaylistThumbnails);
            thumbs[newName] = thumbs[oldName];
            delete thumbs[oldName];
            SettingsData.customPlaylistThumbnails = thumbs;
        }
        const origMap = Object.assign({}, _originalPlaylistNames);
        origMap[newName] = origMap[oldName] || oldName;
        delete origMap[oldName];
        _originalPlaylistNames = origMap;
        showToast("Renamed playlist to: " + newName);
    }

    function moveCustomPlaylistVideos(sourceName, targetName) {
        if (!sourceName || !targetName || sourceName === targetName || !customPlaylists[sourceName]) return;
        const pls = Object.assign({}, customPlaylists);
        const src = pls[sourceName] || [];
        const dst = (pls[targetName] || []).slice();
        for (let i = 0; i < src.length; i++) {
            if (dst.indexOf(src[i]) === -1) dst.push(src[i]);
        }
        pls[targetName] = dst;
        delete pls[sourceName];
        customPlaylists = pls;
        saveCustomPlaylists();
        const qa = (SettingsData.quickAccessPlaylists || []).filter(p => p !== sourceName);
        SettingsData.quickAccessPlaylists = qa;
        showToast("Moved " + src.length + " video(s) to " + targetName);
    }

    function addVideoToPlaylist(name, filePath) {
        if (!name || !filePath) return;
        const pls = Object.assign({}, customPlaylists);
        const list = Array.isArray(pls[name]) ? pls[name].slice() : [];
        if (list.indexOf(filePath) === -1) {
            list.push(filePath);
            pls[name] = list;
            customPlaylists = pls;
            saveCustomPlaylists();
            showToast("Added to " + name);
        }
    }

    function playVideoList(paths, startIndex) {
        if (!Array.isArray(paths) || paths.length === 0) return;
        root.fileList = paths.slice();
        root.currentIndex = Math.max(0, Math.min(paths.length - 1, startIndex || 0));
        root.miniPlayerMode = false;
        root.galleryMode = false;
        root.isPlaying = true;
    }

    function addToQueue(path) {
        if (!path) return;
        if (root.fileList.length === 0) {
            playVideoList([path], 0);
            return;
        }
        const list = root.fileList.slice();
        list.push(path);
        root.fileList = list;
    }

    function playCustomPlaylist(name) {
        const list = customPlaylists[name];
        if (Array.isArray(list) && list.length > 0) {
            activePlaylistName = name;
            playlistShuffled = false;
            playVideoList(list, 0);
            const st = (SettingsData.playlistPlaybackStates && SettingsData.playlistPlaybackStates[name]) ? SettingsData.playlistPlaybackStates[name] : null;
            if (st) {
                playlistLoopMode = st.loopMode || 0;
                if (st.shuffled) toggleShufflePlaylist();
            }
        }
    }

    function saveCustomPlaylists() {
        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
            "savePlaylists",
            root.customPlaylistsPath,
            JSON.stringify(root.customPlaylists, null, 2)
        ]);
    }
    
    // Playback state bindings (driven by VideoCanvas / MediaPlayer)
    property bool isPlaying: false
    property bool pipMode: false
    property bool miniPlayerMode: false
    property real position: 0 // in ms
    property real duration: 0 // in ms
    property real volume: 1.0
    property bool isMuted: false
    readonly property PwNode _pwSink: Pipewire.defaultAudioSink

    PwObjectTracker {
        objects: root._pwSink ? [root._pwSink] : []
    }

    on_PwSinkChanged: {
        if (_pwSink && _pwSink.audio) {
            const v = Math.max(0.0, _pwSink.audio.volume);
            volume = SettingsData.allowExtendedVolume ? v : Math.min(1.0, v);
            isMuted = _pwSink.audio.muted;
        }
    }

    Connections {
        target: SettingsData
        function onAllowExtendedVolumeChanged() {
            if (root._pwSink && root._pwSink.audio) {
                const v = Math.max(0.0, root._pwSink.audio.volume);
                root.volume = SettingsData.allowExtendedVolume ? v : Math.min(1.0, v);
            } else if (!SettingsData.allowExtendedVolume) {
                root.volume = Math.min(1.0, root.volume);
            }
        }
    }

    Connections {
        target: root._pwSink ? root._pwSink.audio : null
        function onVolumeChanged() {
            if (root._pwSink && root._pwSink.audio) {
                const v = Math.max(0.0, root._pwSink.audio.volume);
                const sysVol = SettingsData.allowExtendedVolume ? v : Math.min(1.0, v);
                if (Math.abs(root.volume - sysVol) > 0.001) {
                    root.volume = sysVol;
                }
            }
        }
        function onMutedChanged() {
            if (root._pwSink && root._pwSink.audio && root.isMuted !== root._pwSink.audio.muted) {
                root.isMuted = root._pwSink.audio.muted;
            }
        }
    }
    property real playbackRate: 1.0
    property var audioTracks: []
    property int activeAudioTrack: 0
    property var subtitleTracks: []
    property int activeSubtitleTrack: -1
    property string externalSubtitlePath: ""
    signal requestAudioTrack(int idx)
    signal requestSubtitleTrack(int idx)
    function loadExternalSubtitle(fileUrl) {
        externalSubtitlePath = fileUrl ? fileUrl.toString() : "";
        if (externalSubtitlePath !== "") activeSubtitleTrack = 999;
    }
    function setCustomVideoThumbnail(videoPath, thumbPath) {
        if (!videoPath || !thumbPath) return;
        const all = Object.assign({}, SettingsData.customVideoThumbnails || {});
        all[videoPath] = thumbPath;
        SettingsData.customVideoThumbnails = all;
        if (galleryData && Array.isArray(galleryData.allVideos)) {
            const updated = galleryData.allVideos.slice();
            for (let i = 0; i < updated.length; i++) {
                if (updated[i] && updated[i].path === videoPath) {
                    updated[i] = Object.assign({}, updated[i], { thumbnail: thumbPath });
                }
            }
            galleryData = Object.assign({}, galleryData, { allVideos: updated });
        }
    }
    function setCustomPlaylistThumbnail(playlistName, thumbPath) {
        if (!playlistName) return;
        const all = Object.assign({}, SettingsData.customPlaylistThumbnails || {});
        if (!thumbPath) {
            delete all[playlistName];
        } else {
            all[playlistName] = thumbPath;
        }
        SettingsData.customPlaylistThumbnails = all;
    }
    property real _lastSavedPosMs: 0
    function saveVideoPlaybackState() {
        if (!currentFilePath) return;
        const all = Object.assign({}, SettingsData.videoPlaybackStates || {});
        all[currentFilePath] = {
            position: position,
            playbackRate: playbackRate,
            audioTrack: activeAudioTrack,
            subtitleTrack: activeSubtitleTrack
        };
        SettingsData.videoPlaybackStates = all;
        _lastSavedPosMs = position;
    }
    function getSavedVideoState(path) {
        if (!path || !SettingsData.videoPlaybackStates) return null;
        return SettingsData.videoPlaybackStates[path] || null;
    }
    onPositionChanged: {
        if (currentFilePath && Math.abs(position - _lastSavedPosMs) >= 3000) {
            saveVideoPlaybackState();
        }
    }
    onPlaybackRateChanged: saveVideoPlaybackState()
    onActiveAudioTrackChanged: saveVideoPlaybackState()
    onActiveSubtitleTrackChanged: saveVideoPlaybackState()

    // Video Gallery State
    property bool galleryMode: currentFilePath === ""
    property var galleryData: null
    property bool isGalleryLoading: false
    property var libraryConfig: ({ addedFolders: [], removedFolders: [] })
    readonly property string libraryConfigPath: (Quickshell.env("HOME") || "") + "/.config/dankvideo/library.json"
    property string searchQuery: ""
    property string selectedCategory: "All"

    readonly property var watchedFolders: {
        const list = [];
        const added = (libraryConfig && Array.isArray(libraryConfig.addedFolders)) ? libraryConfig.addedFolders : [];
        for (let i = 0; i < added.length; i++) {
            if (added[i] && list.indexOf(added[i]) === -1) {
                list.push(added[i]);
            }
        }
        return list;
    }

    readonly property string dplayBin: Quickshell.env("DPLAY_BIN") || "dplay"

    onInspectorOpenChanged: {
        if (inspectorOpen && currentFilePath && (!currentMeta || currentMeta.filePath !== currentFilePath)) {
            fetchMetadata();
        }
    }

    onCurrentFilePathChanged: {
        currentMeta = ({});
        if (inspectorOpen && currentFilePath) {
            fetchMetadata();
        }
    }

    Component.onCompleted: {
        const initVid = Quickshell.env("DPLAY_INITIAL_VIDEO");
        if (initVid) {
            root.fileList = [initVid];
            root.currentIndex = 0;
            root.galleryMode = false;
            loadDirectoryFor(initVid);
        } else {
            root.galleryMode = true;
        }
    }

    FileView {
        id: customPlaylistsFileView
        path: root.customPlaylistsPath
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const text = customPlaylistsFileView.text();
                if (text) {
                    const data = JSON.parse(text);
                    if (data && typeof data === "object" && !Array.isArray(data)) {
                        root.customPlaylists = data;
                    }
                }
            } catch (e) {
                console.warn("Failed to parse playlists.json:", e);
            }
        }
    }

    FileView {
        id: libraryConfigFileView
        path: root.libraryConfigPath
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const text = libraryConfigFileView.text();
                if (text) {
                    const data = JSON.parse(text);
                    if (data && typeof data === "object") {
                        root.libraryConfig = {
                            addedFolders: Array.isArray(data.addedFolders) ? data.addedFolders : [],
                            removedFolders: Array.isArray(data.removedFolders) ? data.removedFolders : []
                        };
                    }
                }
            } catch (e) {
                console.warn("Failed to parse library.json:", e);
            }
            if (root.galleryMode) {
                root.loadGallery();
            }
        }
        onLoadFailed: {
            if (root.galleryMode && !galleryData && !isGalleryLoading) {
                root.loadGallery();
            }
        }
    }

    Process {
        id: saveLibraryProc
        running: false
        command: []
    }

    Timer {
        id: saveLibraryDebounce
        interval: 200
        repeat: false
        onTriggered: {
            if (!saveLibraryProc.running) {
                saveLibraryProc.command = [
                    "sh", "-c",
                    'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
                    "saveLibrary",
                    root.libraryConfigPath,
                    JSON.stringify(root.libraryConfig, null, 2)
                ];
                saveLibraryProc.running = true;
            }
        }
    }

    function saveLibraryConfig() {
        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
            "saveLibrary",
            root.libraryConfigPath,
            JSON.stringify(root.libraryConfig, null, 2)
        ]);
    }

    function addWatchedFolder(folderPath) {
        if (!folderPath) return;
        const clean = folderPath.replace(/\/+$/, "");
        const added = (root.libraryConfig.addedFolders || []).slice();
        const removed = (root.libraryConfig.removedFolders || []).slice();

        const remIdx = removed.indexOf(clean);
        if (remIdx !== -1) removed.splice(remIdx, 1);

        if (added.indexOf(clean) === -1) {
            added.push(clean);
        }

        root.libraryConfig = {
            addedFolders: added,
            removedFolders: removed
        };
        saveLibraryConfig();
        showToast("Added folder to video library");
        rescan();
        scanSubfoldersForPlaylists(clean);
    }

    Process {
        id: subfolderScanProc
        running: false
        command: []
        property string rootFolder: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const lines = (text || "").trim().split("\n").filter(l => l.length > 0);
                    if (lines.length === 0) return;
                    const rootDir = subfolderScanProc.rootFolder;
                    const bySub = {};
                    for (let i = 0; i < lines.length; i++) {
                        const filePath = lines[i];
                        const rel = filePath.substring(rootDir.length + 1);
                        const parts = rel.split("/");
                        if (parts.length < 2) continue; // directly in root folder, not a subfolder
                        parts.pop(); // remove filename
                        // e.g. ["Anime"] -> "Anime"; ["Liveaction", "2026"] -> "2026 • Liveaction"
                        const plName = parts.slice().reverse().join(" • ");
                        if (!bySub[plName]) bySub[plName] = [];
                        bySub[plName].push(filePath);
                    }
                    const names = Object.keys(bySub);
                    if (names.length > 0) {
                        const list = [];
                        for (let j = 0; j < names.length; j++) {
                            list.push({ name: names[j], files: bySub[names[j]] });
                        }
                        root.pendingSubfolderRootName = rootDir.split("/").pop();
                        root.pendingSubfolderPlaylists = list;
                        root.subfolderPlaylistPromptOpen = true;
                    }
                } catch (e) {
                    console.warn("Failed to scan subfolders:", e);
                }
            }
        }
    }

    function scanSubfoldersForPlaylists(folderPath) {
        if (!folderPath || subfolderScanProc.running) return;
        subfolderScanProc.rootFolder = folderPath;
        subfolderScanProc.command = [
            "find", folderPath, "-type", "f", "(",
            "-iname", "*.mp4", "-o", "-iname", "*.mkv", "-o", "-iname", "*.webm", "-o",
            "-iname", "*.mov", "-o", "-iname", "*.avi", "-o", "-iname", "*.flv", "-o",
            "-iname", "*.wmv", "-o", "-iname", "*.ogg", "-o", "-iname", "*.m4v", "-o",
            "-iname", "*.ts", "-o", "-iname", "*.m2ts", ")"
        ];
        subfolderScanProc.running = true;
    }

    function confirmSubfolderPlaylists(createPlaylists, selectedNames) {
        if (createPlaylists && Array.isArray(pendingSubfolderPlaylists) && pendingSubfolderPlaylists.length > 0) {
            const pls = Object.assign({}, customPlaylists);
            let count = 0;
            for (let i = 0; i < pendingSubfolderPlaylists.length; i++) {
                const item = pendingSubfolderPlaylists[i];
                if (item && item.name && Array.isArray(item.files) && item.files.length > 0) {
                    if (!Array.isArray(selectedNames) || selectedNames.indexOf(item.name) !== -1) {
                        pls[item.name] = item.files;
                        count++;
                    }
                }
            }
            customPlaylists = pls;
            saveCustomPlaylists();
            showToast("Created " + count + " playlist(s)");
            rescan();
        }
        subfolderPlaylistPromptOpen = false;
        pendingSubfolderPlaylists = [];
        pendingSubfolderRootName = "";
    }

    function removeWatchedFolder(folderPath) {
        if (!folderPath) return;
        const clean = folderPath.replace(/\/+$/, "");
        const added = (root.libraryConfig.addedFolders || []).slice();
        const removed = (root.libraryConfig.removedFolders || []).slice();

        const addIdx = added.indexOf(clean);
        if (addIdx !== -1) added.splice(addIdx, 1);

        if (removed.indexOf(clean) === -1) {
            removed.push(clean);
        }

        root.libraryConfig = {
            addedFolders: added,
            removedFolders: removed
        };
        saveLibraryConfig();
        showToast("Removed folder from library");
        rescan();
    }

    function rescan() {
        loadGallery();
    }

    Process {
        id: galleryProc
        running: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                root.isGalleryLoading = false;
                try {
                    const data = JSON.parse(text);
                    if (data) {
                        root.galleryData = data;
                    }
                } catch (e) {
                    console.warn("Failed to parse video gallery JSON:", e);
                }
            }
        }
        onExited: exitCode => {
            root.isGalleryLoading = false;
            if (root.pendingRescan) {
                root.pendingRescan = false;
                root.loadGallery();
            }
        }
    }

    property bool pendingRescan: false

    function loadGallery() {
        if (galleryProc.running) {
            pendingRescan = true;
            return;
        }
        root.isGalleryLoading = true;
        const cmd = [dplayBin, "-gallery"];
        const rem = (root.libraryConfig && Array.isArray(root.libraryConfig.removedFolders)) ? root.libraryConfig.removedFolders : [];
        if (rem.length > 0) {
            cmd.push("-exclude=" + rem.join(","));
        }
        const added = (root.libraryConfig && Array.isArray(root.libraryConfig.addedFolders)) ? root.libraryConfig.addedFolders : [];
        if (added.length > 0) {
            cmd.push("");
            for (let i = 0; i < added.length; i++) {
                cmd.push(added[i]);
            }
        }
        galleryProc.command = cmd;
        galleryProc.running = true;
    }

    function openVideoFromGallery(filePath, contextPaths) {
        if (!filePath) return;
        const playAll = SettingsData.libraryOpenBehavior === "all";
        if (playAll) {
            const paths = (Array.isArray(contextPaths) && contextPaths.length > 0)
                ? contextPaths.slice()
                : ((galleryData && galleryData.allVideos) ? galleryData.allVideos.map(v => v.path) : [filePath]);
            root.fileList = paths;
            const idx = paths.indexOf(filePath);
            root.currentIndex = idx >= 0 ? idx : 0;
        } else {
            root.fileList = [filePath];
            root.currentIndex = 0;
        }
        root.galleryMode = false;
        root.isPlaying = true;
    }

    function returnToGallery() {
        root.isPlaying = false;
        root.galleryMode = true;
        if (!root.galleryData) {
            root.loadGallery();
        }
    }

    function loadDirectoryFor(filePath) {
        listProc.command = [dplayBin, "-list", filePath];
        listProc.running = true;
    }

    function fetchMetadata() {
        if (!currentFilePath) return;
        infoProc.command = [dplayBin, "-info", currentFilePath];
        infoProc.running = true;
    }

    Process {
        id: listProc
        running: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (data && data.files && data.files.length > 0) {
                        const current = root.currentFilePath;
                        const behavior = SettingsData.externalOpenFolderBehavior || "ask";
                        if (behavior === "ask" && data.files.length > 1) {
                            root.pendingFolderPromptPath = current || data.files[0];
                            root.pendingFolderVideoCount = data.files.length;
                            root.pendingFolderAllVideos = data.files;
                            root.isPlaying = false;
                            root.folderPlayPromptOpen = true;
                        } else if (behavior === "single") {
                            root.fileList = current ? [current] : [data.files[0]];
                            root.currentIndex = 0;
                        } else {
                            root.fileList = data.files;
                            let foundIdx = -1;
                            if (current) {
                                foundIdx = data.files.indexOf(current);
                            }
                            if (foundIdx >= 0) {
                                root.currentIndex = foundIdx;
                            } else if (data.currentIndex >= 0 && data.currentIndex < data.files.length) {
                                root.currentIndex = data.currentIndex;
                            } else {
                                root.currentIndex = 0;
                            }
                        }
                    }
                } catch (e) {
                    console.warn("Failed to parse video list JSON:", e);
                }
            }
        }
    }

    Process {
        id: infoProc
        running: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (data) {
                        root.currentMeta = data;
                    }
                } catch (e) {
                    console.warn("Failed to parse metadata JSON:", e);
                }
            }
        }
    }

    signal openFileDialogRequested()
    signal openSubtitleDialogRequested()
    signal openCoverImageDialogRequested(string playlistName)
    signal sessionRestorePromptRequested()
    function openSubtitleDialog() {
        openSubtitleDialogRequested();
    }
    signal openAddFolderDialogRequested()

    function openAddFolderDialog() {
        openAddFolderDialogRequested();
    }

    Process {
        id: trashProc
        running: false
        command: []
        onExited: exitCode => {
            if (exitCode === 0) {
                root.showToast("Moved video to trash (U to undo)");
                removeCurrentFromList();
            } else {
                root.showToast("Failed to move video to trash", true);
            }
        }
    }

    Process {
        id: restoreProc
        running: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                const restoredPath = text.trim();
                if (restoredPath.length > 0) {
                    root.showToast("Restored video: " + restoredPath.split("/").pop());
                    root.loadDirectoryFor(restoredPath);
                } else {
                    root.showToast("No video to restore", true);
                }
            }
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.showToast("Failed to restore video", true);
            }
        }
    }

    Process {
        id: copyPathProc
        running: false
        command: []
        onExited: exitCode => {
            if (exitCode === 0) {
                root.showToast("File path copied to clipboard");
            } else {
                root.showToast("Failed to copy path", true);
            }
        }
    }

    function openFileDialog() {
        openFileDialogRequested();
    }

    function minimizeToMiniPlayer() {
        if (currentFilePath === "") {
            returnToGallery();
            return;
        }
        if (isFullscreen) isFullscreen = false;
        if (pipMode) pipMode = false;
        miniPlayerMode = true;
        galleryMode = true;
    }

    function expandFromMiniPlayer() {
        miniPlayerMode = false;
        galleryMode = false;
    }

    function togglePip() {
        if (galleryMode) return;
        if (!pipMode && isFullscreen) {
            isFullscreen = false;
        }
        pipMode = !pipMode;
    }

    function toggleLockUI() {
        uiLocked = !uiLocked;
        if (uiLocked) {
            inspectorOpen = false;
        }
    }

    function nextVideo() {
        if (fileList.length <= 1) return;
        let nextIdx = (currentIndex + 1) % fileList.length;
        // Check if next video is skipped
        let attempts = 0;
        while (attempts < fileList.length) {
            const nextPath = fileList[nextIdx];
            if (isAlwaysSkipped(nextPath)) {
                nextIdx = (nextIdx + 1) % fileList.length;
                attempts++;
                continue;
            }
            if (isSkippedOnce(nextPath)) {
                // remove from skippedOnce and advance
                toggleSkipOnce(nextPath);
                nextIdx = (nextIdx + 1) % fileList.length;
                attempts++;
                continue;
            }
            break;
        }
        currentIndex = nextIdx;
    }

    function prevVideo() {
        if (fileList.length <= 1) return;
        let prevIdx = (currentIndex - 1 + fileList.length) % fileList.length;
        let attempts = 0;
        while (attempts < fileList.length) {
            const prevPath = fileList[prevIdx];
            if (isAlwaysSkipped(prevPath)) {
                prevIdx = (prevIdx - 1 + fileList.length) % fileList.length;
                attempts++;
                continue;
            }
            break;
        }
        currentIndex = prevIdx;
    }

    function confirmFolderPlay(playAll) {
        folderPlayPromptOpen = false;
        if (playAll && pendingFolderAllVideos.length > 0) {
            fileList = pendingFolderAllVideos.slice();
            const idx = fileList.indexOf(pendingFolderPromptPath);
            currentIndex = idx >= 0 ? idx : 0;
        } else if (pendingFolderPromptPath) {
            fileList = [pendingFolderPromptPath];
            currentIndex = 0;
        }
        galleryMode = false;
        isPlaying = true;
    }

    function togglePlay() {
        isPlaying = !isPlaying;
    }

    function toggleMute() {
        isMuted = !isMuted;
        if (_pwSink && _pwSink.audio) {
            _pwSink.audio.muted = isMuted;
        }
    }

    function setVolume(v) {
        const clamped = SettingsData.allowExtendedVolume ? Math.max(0.0, v) : Math.max(0.0, Math.min(1.0, v));
        volume = clamped;
        if (clamped > 0 && isMuted) {
            isMuted = false;
        }
        if (_pwSink && _pwSink.audio) {
            _pwSink.audio.volume = clamped;
            if (clamped > 0 && _pwSink.audio.muted) {
                _pwSink.audio.muted = false;
            }
        }
    }

    function seekRelative(deltaMs) {
        const target = Math.max(0, Math.min(duration, position + deltaMs));
        position = target;
    }

    function toggleInspector() {
        inspectorOpen = !inspectorOpen;
    }

    function toggleFullscreen() {
        isFullscreen = !isFullscreen;
    }

    function copyPathToClipboard() {
        if (!currentFilePath) return;
        copyText(currentFilePath);
    }

    function copyText(text) {
        if (!text) return;
        copyPathProc.command = ["dms", "cl", "copy", text];
        copyPathProc.running = true;
    }

    function openContainingFolder() {
        if (!currentFilePath) return;
        const dir = currentMeta.directory || currentFilePath.substring(0, currentFilePath.lastIndexOf("/"));
        Quickshell.execDetached(["xdg-open", dir]);
    }

    function showToast(message, isError) {
        const method = isError ? "error" : "info";
        Quickshell.execDetached([
            "dms", "ipc", "call", "toast", method, message
        ]);
    }

    function moveToTrash() {
        if (!currentFilePath) return;
        lastTrashedPath = currentFilePath;
        trashProc.command = ["gio", "trash", currentFilePath];
        trashProc.running = true;
    }

    function undoTrash() {
        restoreProc.command = lastTrashedPath ? [dplayBin, "-restore", lastTrashedPath] : [dplayBin, "-restore"];
        restoreProc.running = true;
    }

    function removeCurrentFromList() {
        const list = root.fileList.slice();
        list.splice(root.currentIndex, 1);
        root.fileList = list;
        if (root.currentIndex >= list.length) {
            root.currentIndex = Math.max(0, list.length - 1);
        }
    }

    function formatTime(ms) {
        if (isNaN(ms) || ms < 0) return "0:00";
        const totalSecs = Math.floor(ms / 1000);
        const hours = Math.floor(totalSecs / 3600);
        const minutes = Math.floor((totalSecs % 3600) / 60);
        const seconds = totalSecs % 60;

        const secStr = seconds < 10 ? "0" + seconds : "" + seconds;
        if (hours > 0) {
            const minStr = minutes < 10 ? "0" + minutes : "" + minutes;
            return hours + ":" + minStr + ":" + secStr;
        }
        return minutes + ":" + secStr;
    }

    readonly property string _mprisScriptPath: Qt.resolvedUrl("mpris_bridge.py").toString().replace(/^file:\/\//, "")

    Process {
        id: mprisProc
        running: true
        command: ["python3", root._mprisScriptPath]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const msg = JSON.parse(line);
                    if (msg.cmd === "play") {
                        if (!root.isPlaying) root.isPlaying = true;
                    } else if (msg.cmd === "pause") {
                        if (root.isPlaying) root.isPlaying = false;
                    } else if (msg.cmd === "playPause") {
                        root.isPlaying = !root.isPlaying;
                    } else if (msg.cmd === "stop") {
                        root.isPlaying = false;
                        root.position = 0;
                    } else if (msg.cmd === "next") {
                        if (root.fileList.length > 1 && root.currentIndex < root.fileList.length - 1) {
                            root.currentIndex = root.currentIndex + 1;
                        } else if (root.playlistLoopMode === 1 && root.fileList.length > 0) {
                            root.currentIndex = 0;
                        }
                    } else if (msg.cmd === "previous") {
                        if (root.position > 3000) {
                            root.position = 0;
                        } else if (root.fileList.length > 1 && root.currentIndex > 0) {
                            root.currentIndex = root.currentIndex - 1;
                        }
                    } else if (msg.cmd === "seek") {
                        root.seekRelative(Math.round((msg.offsetUs || 0) / 1000));
                    } else if (msg.cmd === "setPosition") {
                        root.position = Math.max(0, Math.min(root.duration, Math.round((msg.positionUs || 0) / 1000)));
                    } else if (msg.cmd === "setVolume") {
                        root.setVolume(msg.value);
                    } else if (msg.cmd === "setRate") {
                        root.playbackRate = Math.max(0.25, Math.min(4.0, msg.value));
                    } else if (msg.cmd === "setLoopStatus") {
                        root.playlistLoopMode = msg.value === "Playlist" ? 1 : (msg.value === "Track" ? 2 : 0);
                    } else if (msg.cmd === "setShuffle") {
                        if (root.playlistShuffled !== !!msg.value) root.toggleShufflePlaylist();
                    }
                } catch (e) {}
            }
        }
        onStarted: root._syncMpris()
    }

    function _syncMpris() {
        if (!mprisProc.running) return;
        const hasMedia = root.currentFilePath !== "";
        const status = !hasMedia ? "Stopped" : (root.isPlaying ? "Playing" : "Paused");
        const title = hasMedia ? root.currentFileName : "";
        const url = hasMedia ? ("file://" + root.currentFilePath) : "";
        const payload = {
            playbackStatus: status,
            loopStatus: root.playlistLoopMode === 2 ? "Track" : (root.playlistLoopMode === 1 ? "Playlist" : "None"),
            rate: root.playbackRate,
            shuffle: root.playlistShuffled,
            title: title,
            url: url,
            artUrl: "",
            lengthUs: Math.round(root.duration * 1000),
            positionUs: Math.round(root.position * 1000),
            volume: root.isMuted ? 0.0 : root.volume,
            canGoNext: hasMedia && (root.currentIndex < root.fileList.length - 1 || root.playlistLoopMode === 1),
            canGoPrevious: hasMedia && (root.currentIndex > 0 || root.position > 3000),
            canPlay: hasMedia,
            canPause: hasMedia,
            canSeek: hasMedia && root.duration > 0
        };
        mprisProc.write(JSON.stringify(payload) + "\n");
    }

    property bool _restoringSession: false

    function saveSessionState() {
        if (_restoringSession || !currentFilePath || fileList.length === 0) return;
        SettingsData.lastSessionFileList = fileList.slice();
        SettingsData.lastSessionIndex = currentIndex;
        SettingsData.lastSessionWasPlaying = isPlaying;
        SettingsData.lastSessionWasMini = miniPlayerMode;
        SettingsData.lastSessionWasFullscreen = isFullscreen;
        SettingsData.lastSessionPlaylistName = activePlaylistName || "";
    }

    function restoreLastSession(modeOverride) {
        const list = SettingsData.lastSessionFileList || [];
        if (list.length === 0) return;
        const mode = modeOverride || SettingsData.sessionRestoreMode || "paused_mini";
        if (mode === "never") return;
        if (mode === "ask") {
            sessionRestorePromptRequested();
            return;
        }
        root._restoringSession = true;
        const targetIdx = Math.max(0, Math.min(list.length - 1, SettingsData.lastSessionIndex || 0));
        root.fileList = list.slice();
        root.currentIndex = targetIdx;
        root.activePlaylistName = SettingsData.lastSessionPlaylistName || "";
        if (mode === "paused_mini") {
            root.isFullscreen = false;
            root.miniPlayerMode = true;
            root.galleryMode = true;
            root.isPlaying = false;
        } else if (mode === "playing_mini") {
            root.isFullscreen = false;
            root.miniPlayerMode = true;
            root.galleryMode = true;
            root.isPlaying = true;
        } else if (mode === "playing_fullscreen") {
            root.miniPlayerMode = false;
            root.galleryMode = false;
            root.isFullscreen = true;
            root.isPlaying = true;
        } else if (mode === "previous") {
            const wasMini = !!SettingsData.lastSessionWasMini;
            root.isFullscreen = !!SettingsData.lastSessionWasFullscreen;
            root.miniPlayerMode = wasMini;
            root.galleryMode = wasMini;
            root.isPlaying = !!SettingsData.lastSessionWasPlaying;
        }
        root._restoringSession = false;
        if (root.currentFilePath) {
            Qt.callLater(() => {
                root.restoreVideoPlaybackState(root.currentFilePath);
                if (mode === "paused_mini") root.isPlaying = false;
            });
        }
    }

    Timer {
        interval: 100
        running: true
        repeat: false
        onTriggered: {
            if (root.fileList.length === 0 && SettingsData.lastSessionFileList && SettingsData.lastSessionFileList.length > 0) {
                root.restoreLastSession();
            }
        }
    }

    Connections {
        target: root
        function onFileListChanged() { root.saveSessionState(); }
        function onIsPlayingChanged() { root._syncMpris(); root.saveSessionState(); }
        function onCurrentFilePathChanged() { root._syncMpris(); root.saveSessionState(); }
        function onDurationChanged() { root._syncMpris(); }
        function onVolumeChanged() { root._syncMpris(); }
        function onIsMutedChanged() { root._syncMpris(); }
        function onPlaybackRateChanged() { root._syncMpris(); }
        function onPlaylistLoopModeChanged() { root._syncMpris(); }
        function onPlaylistShuffledChanged() { root._syncMpris(); }
        function onCurrentIndexChanged() { root._syncMpris(); root.saveSessionState(); }
        function onMiniPlayerModeChanged() { root.saveSessionState(); }
        function onIsFullscreenChanged() { root.saveSessionState(); }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.isPlaying && root.currentFilePath !== ""
        onTriggered: root._syncMpris()
    }
}
