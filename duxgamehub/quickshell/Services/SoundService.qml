pragma Singleton

import QtQuick
import QtMultimedia
import Quickshell
import qs.Common

Singleton {
    id: root

    readonly property bool enabled: SettingsData.uiSoundsEnabled
    property bool fullscreenMusicActive: false
    property string activeTuneGameId: ""
    property bool tunePlaying: false

    AudioOutput {
        id: musicOut
        volume: root.tunePlaying ? 0.0 : 0.2
        Behavior on volume { enabled: Theme.animationsEnabled; NumberAnimation { duration: 400 } }
    }

    AudioOutput {
        id: tuneOut
        volume: 0.32
    }

    MediaPlayer {
        id: bgMusic
        source: Qt.resolvedUrl("../Assets/audio/background.mp3")
        audioOutput: musicOut
        loops: MediaPlayer.Infinite
    }

    MediaPlayer {
        id: gameTunePlayer
        audioOutput: tuneOut
        loops: MediaPlayer.Infinite
    }

    readonly property bool tunesEnabled: enabled && (SettingsData.soundGameTunes === true)
    readonly property bool fullscreenTunesEnabled: enabled && (SettingsData.soundFullscreenTunes === true)
    onTunesEnabledChanged: {
        if (!tunesEnabled)
            stopGameTune();
    }
    onFullscreenTunesEnabledChanged: {
        if (!fullscreenTunesEnabled) {
            carouselTuneTimer.stop();
            stopGameTune();
        }
    }

    property var _pendingCarouselGame: null
    Timer {
        id: carouselTuneTimer
        interval: 2200
        repeat: false
        onTriggered: {
            if (root.fullscreenTunesEnabled && root.fullscreenMusicActive && root._pendingCarouselGame?.id)
                root._startTune(root._pendingCarouselGame);
        }
    }

    function scheduleCarouselTune(game) {
        carouselTuneTimer.stop();
        if (!fullscreenTunesEnabled || !fullscreenMusicActive || !game?.id) {
            if (activeTuneGameId !== "")
                stopGameTune();
            _pendingCarouselGame = null;
            return;
        }
        if (activeTuneGameId === game.id)
            return;
        stopGameTune();
        _pendingCarouselGame = game;
        carouselTuneTimer.restart();
    }

    function _startTune(game) {
        const gid = game.id;
        activeTuneGameId = gid;
        Backend.call("games.tune", {
            "id": gid,
            "fetch": true
        }, res => {
            if (root.activeTuneGameId !== gid)
                return;
            if (res && res.ready && res.path) {
                if (gameTunePlayer.source.toString() !== res.path)
                    gameTunePlayer.source = res.path;
                gameTunePlayer.play();
                root.tunePlaying = true;
            }
        });
    }

    function playGameTune(game) {
        carouselTuneTimer.stop();
        if (!tunesEnabled || !game?.id) {
            stopGameTune();
            return;
        }
        _startTune(game);
    }

    function stopGameTune() {
        carouselTuneTimer.stop();
        _pendingCarouselGame = null;
        activeTuneGameId = "";
        tunePlaying = false;
        gameTunePlayer.stop();
    }

    onFullscreenMusicActiveChanged: syncMusic()
    onEnabledChanged: syncMusic()
    readonly property bool musicEnabled: enabled && SettingsData.soundBgMusic
    onMusicEnabledChanged: syncMusic()

    function syncMusic() {
        if (musicEnabled && fullscreenMusicActive)
            bgMusic.play();
        else
            bgMusic.pause();
    }

    SoundEffect {
        id: navSound
        source: Qt.resolvedUrl("../Assets/audio/navigation.wav")
        muted: !root.enabled || !SettingsData.soundNav
        volume: (root.enabled && SettingsData.soundNav) ? 0.45 : 0.0
    }

    SoundEffect {
        id: activateSound
        source: Qt.resolvedUrl("../Assets/audio/activation.wav")
        // activation.wav is identical to _EnterGameDetails.wav, so gate it with soundEnterExit.
        muted: !root.enabled || !SettingsData.soundEnterExit
        volume: (root.enabled && SettingsData.soundEnterExit) ? 0.5 : 0.0
    }

    SoundEffect {
        id: enterDetailsSound
        source: Qt.resolvedUrl("../Assets/audio/_EnterGameDetails.wav")
        muted: !root.enabled || !SettingsData.soundEnterExit
        volume: (root.enabled && SettingsData.soundEnterExit) ? 0.55 : 0.0
    }

    SoundEffect {
        id: exitDetailsSound
        source: Qt.resolvedUrl("../Assets/audio/_ExitGameDetails.wav")
        muted: !root.enabled || !SettingsData.soundEnterExit
        volume: (root.enabled && SettingsData.soundEnterExit) ? 0.5 : 0.0
    }

    SoundEffect {
        id: notifySound
        source: Qt.resolvedUrl("../Assets/audio/_Notification.wav")
        muted: !root.enabled || !SettingsData.soundNotifications
        volume: (root.enabled && SettingsData.soundNotifications) ? 0.55 : 0.0
    }

    function playNav() {
        if (enabled && SettingsData.soundNav && navSound.status === SoundEffect.Ready)
            navSound.play();
    }

    function playActivate() {
        if (enabled && SettingsData.soundEnterExit && activateSound.status === SoundEffect.Ready)
            activateSound.play();
    }

    function playEnterDetails() {
        if (enabled && SettingsData.soundEnterExit && enterDetailsSound.status === SoundEffect.Ready)
            enterDetailsSound.play();
    }

    function playExitDetails() {
        if (enabled && SettingsData.soundEnterExit && exitDetailsSound.status === SoundEffect.Ready)
            exitDetailsSound.play();
    }

    function playNotify() {
        if (enabled && SettingsData.soundNotifications && notifySound.status === SoundEffect.Ready)
            notifySound.play();
    }
}
