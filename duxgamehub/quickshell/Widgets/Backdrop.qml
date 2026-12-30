import QtQuick
import QtQuick.Effects
import qs.Common

// Fills the window with a game's artwork, fading into the window color where text goes.
Item {
    id: root

    property var game: null
    property real shift: 0
    readonly property string hero: game?.art?.hero ?? ""
    readonly property string picture: hero || game?.art?.grid || game?.art?.icon || game?.icon || ""
    readonly property string wanted: Paths.fileUrl(picture).toString()
    property Item front: null
    // The first picture is just there; only a change of picture is animated.
    property bool settled: false

    onFrontChanged: {
        if (front)
            Qt.callLater(() => settled = true);
    }

    function load() {
        if (front && front.source.toString() === wanted)
            return;
        const next = front === first ? second : first;
        next.blurred = !hero;
        next.source = wanted;
        if (!picture)
            front = null;
        else if (next.status === Image.Ready)
            front = next;
    }

    clip: true
    onPictureChanged: {
        // Large pictures: always debounce rapid filter/carousel switches so QSGRenderThread never churns MultiEffect layers.
        pause.restart();
    }
    Component.onCompleted: load()

    Timer {
        id: pause
        interval: 120
        onTriggered: root.load()
    }

    component Layer: Image {
        id: layer

        property bool blurred: false
        readonly property bool shown: root.front === layer

        width: root.width
        height: root.height
        y: -root.shift * 0.3
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // A tiny copy is most of the blur.
        sourceSize.height: blurred ? 64 : Math.min(1080, Math.round(root.height * Screen.devicePixelRatio))
        opacity: shown ? 1 : 0
        visible: opacity > 0 && width > 0 && height > 0
        scale: shown || !Theme.animationsEnabled ? 1 : 1.06
        layer.enabled: blurred && visible && status === Image.Ready && width > 0 && height > 0
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1
            blurMax: 48
            autoPaddingEnabled: false
        }
        onStatusChanged: {
            if (shown || source.toString() !== root.wanted)
                return;
            if (status === Image.Ready)
                root.front = layer;
            else if (status === Image.Error)
                root.front = null;
        }

        Behavior on opacity {
            enabled: Theme.animationsEnabled && root.settled
            NumberAnimation {
                duration: Theme.motionMs(380)
                easing.type: Easing.OutCubic
                onRunningChanged: {
                    // Defer clearing source off the animation callback to avoid QSGRenderThread texture teardown races.
                    if (!running && !layer.shown && layer.source.toString() !== root.wanted)
                        Qt.callLater(() => {
                            if (!layer.shown && layer.source.toString() !== root.wanted)
                                layer.source = "";
                        });
                }
            }
        }

        Behavior on scale {
            enabled: Theme.animationsEnabled && root.settled
            NumberAnimation {
                duration: Theme.motionMs(900)
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.hostSurface
        opacity: root.front ? 0 : 1
        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation { duration: Theme.motionMs(260) }
        }
    }

    Layer {
        id: first
    }

    Layer {
        id: second
    }

    Rectangle {
        id: dimLayer
        readonly property real bottomDim: Math.max(0, Math.min(1, (SettingsData.carouselDimming ?? 40) / 100))

        anchors.fill: parent
        // Drive darkness via opacity so Qt6 always repaints smoothly on every slider tick.
        opacity: bottomDim
        gradient: Gradient {
            GradientStop { position: 0;    color: "#73000000" }
            GradientStop { position: 0.18; color: "#47000000" }
            GradientStop { position: 0.36; color: "#33000000" }
            GradientStop { position: 0.55; color: "#61000000" }
            GradientStop { position: 0.8;  color: "#d1000000" }
            GradientStop { position: 1;    color: "#f5000000" }
        }
    }

    Rectangle {
        anchors.fill: parent
        opacity: dimLayer.bottomDim
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0;   color: "#94000000" }
            GradientStop { position: 0.6; color: "#00000000" }
        }
    }
}
