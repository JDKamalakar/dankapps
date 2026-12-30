import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services

DButton {
    id: root

    property var game: null
    property var selectedDlcs: []
    property bool groupRight: false
    readonly property real innerRightR: Theme.groupedListInnerRadius ?? 6
    readonly property bool pillRight: !groupRight || hovered || visualFocus || pressed
    showDefaultFocusRing: !groupRight
    topRightRadius: pillRight ? radius : innerRightR
    bottomRightRadius: pillRight ? radius : innerRightR

    Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    // Smooth morphing outer focus ring (matches PlayButton's exact animated corner radii, always Theme.focusRingColor)
    Rectangle {
        visible: root.groupRight && opacity > 0.01
        opacity: root.visualFocus ? 1 : 0
        anchors.fill: parent
        anchors.margins: -3
        z: 5
        color: "transparent"
        topLeftRadius: root.radius + 3
        bottomLeftRadius: root.radius + 3
        topRightRadius: root.topRightRadius + 3
        bottomRightRadius: root.bottomRightRadius + 3
        border.width: 2
        border.color: Theme.focusRingColor
        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
    readonly property string gameId: game?.id ?? ""
    readonly property bool running: Games.isRunning(gameId)
    readonly property string prepLabel: Games.settingUp[gameId] ?? ""
    readonly property bool preparing: prepLabel !== ""
    readonly property bool stopping: running && Games.isStopping(gameId)
    readonly property bool stuck: running && Games.canForce(gameId)

    // Only the icon, with the words in its tooltip, where there is little room.
    property bool compact: false
    readonly property bool gone: game?.gone === true && !running
    readonly property var installDl: game?.name ? Downloads.find(game.name) : null
    readonly property bool installing: Downloads.isWorking(installDl)
    readonly property real installPct: (installDl && installDl.total > 0) ? Math.max(0, Math.min(1, installDl.done / installDl.total)) : 0
    readonly property bool canInstall: gone && !!(game?.launcher) && !installing
    readonly property string label: {
        if (installing)
            return Math.round(installPct * 100) + "%";
        if (preparing)
            return prepLabel;
        if (canInstall)
            return (selectedDlcs && selectedDlcs.length > 0) ? I18n.tr("Install (+%1)").arg(selectedDlcs.length) : I18n.tr("Install");
        if (gone)
            return I18n.tr("Not installed");
        if (!running)
            return I18n.tr("Play");
        if (stopping)
            return I18n.tr("Stopping…");
        return stuck ? I18n.tr("Force stop") : I18n.tr("Stop");
    }

    buttonHeight: Theme.buttonHeightM
    minimumWidth: compact ? buttonHeight : (preparing ? 188 : 148)
    busy: stopping || preparing

    iconName: preparing ? "hourglass_top" : running ? "stop" : (canInstall || installing) ? "download" : gone ? "error" : "play_arrow"
    text: compact ? "" : label
    tooltipText: compact ? label : null
    Accessible.name: label
    variant: running || installing || preparing || (gone && !canInstall) ? "tonal" : "filled"
    danger: stuck
    onClicked: canInstall ? Games.install(game, selectedDlcs) : Games.toggle(game)

    // Smooth live progress fill across the button while installing
    Rectangle {
        visible: root.installing
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width * root.installPct
        radius: parent.height / 2
        color: Theme.withAlpha(Theme.primary, 0.42)
        z: -1
        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
}
