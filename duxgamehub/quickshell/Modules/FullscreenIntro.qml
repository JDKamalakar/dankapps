pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import qs.Common
import qs.DCommon.Widgets

FocusScope {
    id: root

    property bool fadingOut: false

    signal finished

    focus: true

    function skip() {
        if (fadingOut)
            return;
        fadingOut = true;
        player.stop();
        fadeTimer.restart();
    }

    Component.onCompleted: {
        forceActiveFocus();
        player.play();
    }

    Component.onDestruction: player.stop()

    Timer {
        id: fadeTimer
        interval: Theme.animationsEnabled ? 380 : 0
        onTriggered: root.finished()
    }

    // Safety fallback in case the video fails to emit EndOfMedia
    Timer {
        interval: 12000
        running: !root.fadingOut
        onTriggered: root.skip()
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.fadingOut ? 0.0 : 1.0

        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 360
                easing.type: Easing.OutCubic
            }
        }

        AudioOutput {
            id: audioOutput
            muted: !SettingsData.uiSoundsEnabled || !SettingsData.soundIntroVideo
            volume: muted ? 0.0 : 1.0
        }

        MediaPlayer {
            id: player
            source: Qt.resolvedUrl("../Assets/fullscreen-intro.mp4")
            audioOutput: audioOutput
            videoOutput: videoOutput
            loops: 1

            onMediaStatusChanged: {
                if (mediaStatus === MediaPlayer.EndOfMedia)
                    root.skip();
            }
            onErrorOccurred: (error, errorString) => {
                root.skip();
            }
        }

        VideoOutput {
            id: videoOutput
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
        }

        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spacingXL
            width: skipText.implicitWidth + Theme.spacingL * 1.4
            height: 34
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.45)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.2)
            opacity: root.fadingOut ? 0.0 : 0.85

            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 200 }
            }

            StyledText {
                id: skipText
                anchors.centerIn: parent
                text: I18n.tr("Press any key or click to skip")
                font.pixelSize: Theme.fontSizeSmall
                color: "#FFFFFF"
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.skip()
        }
    }

    Keys.onPressed: event => {
        event.accepted = true;
        root.skip();
    }
}
