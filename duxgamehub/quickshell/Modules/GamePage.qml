pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtMultimedia
import qs.DCommon.Common
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

FocusScope {
    id: root

    focus: true

    required property var game
    property real topInset: 0
    // 0 to 1 while the page opens: the text follows the artwork in.
    property real arrival: 1
    readonly property real textArrival: Math.max(0, Math.min(1, (arrival - 0.45) / 0.55))
    readonly property bool running: Games.isRunning(game?.id ?? "")
    readonly property bool windows: Games.isWindows(game)
    readonly property real sideInset: width > 720 ? Theme.spacingXL * 2 : Theme.spacingL
    readonly property var details: game ? [
        ...(game.gone && Games.sizeLabel(game) !== "" ? [
            {
                "label": I18n.tr("Space required"),
                "value": Games.sizeLabel(game)
            }
        ] : []),
        {
            "label": I18n.tr("Playtime"),
            "value": Games.playtime(game)
        },
        {
            "label": I18n.tr("Last played"),
            "value": Games.lastPlayed(game)
        },
        ...(game.launcher && !windows ? [] : [
            {
                "label": I18n.tr("Platform"),
                "value": windows ? I18n.tr("Windows") : I18n.tr("Linux"),
                "logo": true
            }
        ]),
        ...(windows && !game.launcher ? [
            {
                "label": I18n.tr("Runs with"),
                "value": Runners.nameFor(game)
            }
        ] : []),
        ...(game.collections?.length > 0 ? [
            {
                "label": I18n.tr("Collections"),
                "value": game.collections.join(", ")
            }
        ] : []),
        ...(game.developer ? [
            {
                "label": I18n.tr("Developer"),
                "value": game.developer
            }
        ] : []),
        ...(game.publisher ? [
            {
                "label": I18n.tr("Publisher"),
                "value": game.publisher
            }
        ] : []),
        ...(game.releaseDate ? [
            {
                "label": I18n.tr("Release date"),
                "value": game.releaseDate
            }
        ] : []),
        ...(game.rating > 0 ? [
            {
                "label": I18n.tr("Metacritic"),
                "value": game.rating + " / 100"
            }
        ] : []),
        ...(game.achievementsTotal > 0 ? [
            {
                "label": I18n.tr("Achievements"),
                "value": game.achievementsUnlocked > 0 ? (game.achievementsUnlocked + " / " + game.achievementsTotal) : String(game.achievementsTotal)
            }
        ] : []),
        ...(game.languages?.length > 0 ? [
            {
                "label": I18n.tr("Languages"),
                "value": game.languages.slice(0, 5).join(", ") + (game.languages.length > 5 ? " +" + (game.languages.length - 5) : "")
            }
        ] : []),
        {
            "label": I18n.tr("Starts"),
            "value": game.launcher ? I18n.tr("Through %1").arg(Games.launcherName(game)) : Paths.shortenHome(game.exec) + (game.args ? " " + game.args : "")
        },
        ...(!game.gone && Games.sizeLabel(game) !== "" ? [
            {
                "label": I18n.tr("Size on disk"),
                "value": Games.sizeLabel(game)
            }
        ] : [])
    ] : []

    onWindowsChanged: {
        if (windows)
            Runners.refresh();
    }

    signal backRequested
    signal editRequested
    signal envEditRequested
    signal artworkRequested
    signal removeRequested
    signal settingsRequested
    signal collectionRequested
    signal savesRequested

    // Play navigation sound whenever the selector moves between controls on the detail page.
    property Item _lastNavFocus: null
    readonly property Item _curWinFocus: Window.activeFocusItem
    on_CurWinFocusChanged: {
        const next = _curWinFocus;
        const prev = _lastNavFocus;
        _lastNavFocus = next;
        if (!visible || !next || !prev || next === prev)
            return;
        if (mediaMenuOpen || achMenuOpen || langMenuOpen || dlcMenuOpen || descExpanded)
            return;
        for (let p = next; p; p = p.parent) {
            if (p === root) {
                SoundService.playNav();
                return;
            }
        }
    }

    OnDemand {
        id: collections

        sourceComponent: CollectionsMenu {
            parent: collect
            game: root.game
            onNewRequested: root.collectionRequested()
        }
    }

    component GroupedAction: Rectangle {
        id: btn

        property string iconName: ""
        property bool iconFilled: false
        property color iconColor: Theme.surfaceText
        property string tooltipText: ""
        property string labelText: ""
        property int badgeCount: 0
        property bool isFirst: false
        property bool isLast: false
        property bool activeStyle: false
        property color activeColor: Theme.withAlpha(Theme.primary, 0.22)
        property bool alwaysExpanded: false
        property bool keepInnerShape: false
        property real iconSize: Theme.iconSize
        property real labelPixelSize: Theme.fontSizeSmall
        property bool danger: false

        readonly property real outerR: height / 2
        readonly property real innerR: 6
        property bool _hoverLatched: false
        readonly property bool highlighted: _hoverLatched || btnMouse.pressed || activeFocus
        readonly property bool expanded: alwaysExpanded || ((_hoverLatched || activeFocus) && labelText !== "")

        Timer {
            id: hoverCollapseTimer
            interval: 220
            repeat: false
            onTriggered: if (!btnMouse.containsMouse) _hoverLatched = false
        }
        Connections {
            target: btnMouse
            function onContainsMouseChanged() {
                if (btnMouse.containsMouse) {
                    hoverCollapseTimer.stop();
                    _hoverLatched = true;
                } else {
                    hoverCollapseTimer.restart();
                }
            }
        }

        signal clicked

        width: expanded ? Math.max(height, btnRow.implicitWidth + Theme.spacingL * 1.4) : height
        height: Theme.buttonHeightM
        clip: false
        activeFocusOnTab: enabled
        topLeftRadius: (isFirst || (highlighted && !keepInnerShape)) ? outerR : innerR
        bottomLeftRadius: (isFirst || (highlighted && !keepInnerShape)) ? outerR : innerR
        topRightRadius: (isLast || (highlighted && !keepInnerShape)) ? outerR : innerR
        bottomRightRadius: (isLast || (highlighted && !keepInnerShape)) ? outerR : innerR
        color: {
            if (!enabled)
                return Theme.withAlpha(Theme.surfaceContainerHigh, 0.35);
            if (activeStyle)
                return activeColor;
            if (btnMouse.containsMouse || btnMouse.pressed)
                return danger ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.92);
            return Theme.withAlpha(Theme.surfaceContainerHigh, 0.72);
        }
        border.width: activeStyle ? 0 : 1
        border.color: Theme.outlineMedium ?? Theme.outlineVariant
        opacity: enabled ? 1 : 0.45

        // Smooth morphing outer FocusRing (follows button corner radii seamlessly, always Theme.focusRingColor)
        Rectangle {
            visible: opacity > 0.01
            opacity: btn.activeFocus ? 1 : 0
            anchors.fill: parent
            anchors.margins: -3
            z: 5
            color: "transparent"
            topLeftRadius: btn.topLeftRadius + 3
            bottomLeftRadius: btn.bottomLeftRadius + 3
            topRightRadius: btn.topRightRadius + 3
            bottomRightRadius: btn.bottomRightRadius + 3
            border.width: 2
            border.color: Theme.focusRingColor
            Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }

        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

        Keys.onReturnPressed: if (enabled) clicked()
        Keys.onSpacePressed: if (enabled) clicked()

        Accessible.role: Accessible.Button
        Accessible.name: labelText || tooltipText
        Accessible.onPressAction: if (enabled) clicked()

        DRipple {
            id: btnRipple
            rippleColor: btn.danger ? Theme.error : Theme.primary
            topLeftRadius: btn.topLeftRadius
            bottomLeftRadius: btn.bottomLeftRadius
            topRightRadius: btn.topRightRadius
            bottomRightRadius: btn.bottomRightRadius
        }

        Row {
            id: btnRow
            anchors.centerIn: parent
            spacing: Theme.spacingXS

            Item {
                width: btn.iconSize
                height: btn.iconSize
                anchors.verticalCenter: parent.verticalCenter

                DIcon {
                    id: btnIcon
                    anchors.centerIn: parent
                    name: btn.iconName
                    filled: btn.iconFilled
                    size: btn.iconSize
                    color: btn.enabled ? btn.iconColor : Theme.surfaceVariantText
                    onNameChanged: iconSwapAnim.restart()
                    SequentialAnimation {
                        id: iconSwapAnim
                        ParallelAnimation {
                            NumberAnimation { target: btnIcon; property: "scale"; from: 0.6; to: 1.0; duration: 220; easing.type: Easing.OutBack }
                            NumberAnimation { target: btnIcon; property: "opacity"; from: 0.25; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Rectangle {
                    visible: btn.badgeCount > 1
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -4
                    anchors.rightMargin: -6
                    width: Math.max(15, badgeLbl.implicitWidth + 5)
                    height: 15
                    radius: 7.5
                    color: Theme.primary

                    StyledText {
                        id: badgeLbl
                        anchors.centerIn: parent
                        text: String(btn.badgeCount)
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: Theme.onPrimary
                    }
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: btn.expanded
                text: btn.labelText
                font.pixelSize: btn.labelPixelSize
                font.weight: Font.Medium
                color: btn.enabled ? btn.iconColor : Theme.surfaceVariantText
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: mouse => btnRipple.trigger(mouse.x, mouse.y)
            onClicked: btn.clicked()
        }
    }

    Backdrop {
        anchors.fill: parent
        game: root.game
        shift: page.contentY
    }

    DFlickable {
        id: page

        visible: !SettingsData.solarisDetailPanel
        anchors.fill: parent
        contentHeight: Math.max(height, body.height + root.topInset + back.height + Theme.spacingXL * 3 + Gamepad.hintsHeight)
        clip: true

        Column {
            id: body

            x: root.sideInset
            y: page.contentHeight - height - Theme.spacingXL * 1.5 - Gamepad.hintsHeight + (1 - root.textArrival) * Theme.spacingXL * 2
            opacity: root.textArrival
            width: parent.width - root.sideInset * 2
            spacing: Theme.spacingXL

            GameTitle {
                width: Math.min(parent.width, 760)
                logoHeight: Math.max(72, Math.min(220, root.height * 0.26))
                game: root.game
            }

            Rectangle {
                id: descCard
                property bool expanded: false
                visible: !!root.game?.description
                width: Math.min(parent.width, 720)
                height: Math.min(descText.implicitHeight + Theme.spacingM * 2, 84)
                radius: Theme.cornerRadiusL
                color: (descMouse.containsMouse || activeFocus) ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.45) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.25)
                border.width: activeFocus ? Theme.currentRingWidth : 1
                border.color: activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.3)
                clip: true
                activeFocusOnTab: descText.truncated

                Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                Keys.onReturnPressed: event => { if (descText.truncated) { expanded = true; event.accepted = true; } }
                Keys.onSpacePressed: event => { if (descText.truncated) { expanded = true; event.accepted = true; } }

                StyledText {
                    id: descText
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.spacingM
                    text: root.game?.description ?? ""
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceTextMedium
                    wrapMode: Text.WordWrap
                    lineHeight: 1.25
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: descText.truncated
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingS
                    text: Gamepad.hinting ? I18n.tr("More (A)") : I18n.tr("More")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    font.weight: Font.DemiBold
                    color: Theme.primary
                }

                MouseArea {
                    id: descMouse
                    anchors.fill: parent
                    hoverEnabled: descText.truncated
                    enabled: descText.truncated
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: descCard.expanded = true
                }
            }

            // Achievements progress bar card (ss7 style)
            Rectangle {
                readonly property int unlocked: root.game?.achievementsUnlocked ?? 0
                readonly property int total: root.game?.achievementsTotal ?? 0
                readonly property int pct: total > 0 ? Math.round((unlocked / total) * 100) : 0
                visible: total > 0
                width: Math.min(parent.width, 420)
                height: 54
                radius: Theme.cornerRadiusM
                color: Theme.withAlpha("#000000", 0.48)
                border.width: 1
                border.color: Theme.withAlpha("#ffffff", 0.14)

                Column {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingS
                    spacing: 6

                    Item {
                        width: parent.width
                        height: 18
                        StyledText {
                            anchors.left: parent.left
                            text: I18n.tr("Achievements: %1 / %2").arg(parent.parent.parent.unlocked).arg(parent.parent.parent.total)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                        StyledText {
                            anchors.right: parent.right
                            text: "(" + parent.parent.parent.pct + "%)"
                            font.pixelSize: Theme.fontSizeSmall
                            color: "#d8d8d8"
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.withAlpha("#ffffff", 0.18)

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, parent.parent.parent.pct / 100))
                            height: parent.height
                            radius: 3
                            color: "#f5c451"
                            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            Flow {
                visible: (root.game?.genres?.length ?? 0) > 0
                width: parent.width
                spacing: Theme.spacingXS

                Repeater {
                    model: root.game?.genres ?? []

                    Rectangle {
                        required property string modelData
                        width: fsGenreTxt.implicitWidth + Theme.spacingM * 1.4
                        height: 26
                        radius: 13
                        color: Theme.withAlpha(Theme.primary, 0.22)

                        StyledText {
                            id: fsGenreTxt
                            anchors.centerIn: parent
                            text: parent.modelData
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.primary
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: Theme.spacingM

                PlayButton {
                    id: play
                    focus: true
                    KeyNavigation.right: edit
                    KeyNavigation.up: back
                    game: root.game
                }

                // M3E grouped action buttons (Artwork removed — Edit covers it)
                Row {
                    id: actionGroup
                    spacing: Theme.groupedListGap ?? 4

                    GroupedAction {
                        id: edit
                        isFirst: true
                        KeyNavigation.left: play
                        KeyNavigation.right: favorite
                        KeyNavigation.up: back
                        iconName: "edit"
                        labelText: I18n.tr("Edit")
                        tooltipText: I18n.tr("Edit")
                        onClicked: root.editRequested()
                    }

                    GroupedAction {
                        id: favorite
                        KeyNavigation.left: edit
                        KeyNavigation.right: collect
                        KeyNavigation.up: back
                        iconName: "favorite"
                        iconFilled: root.game?.favorite === true
                        iconColor: iconFilled ? Theme.primary : Theme.surfaceText
                        activeStyle: iconFilled
                        labelText: root.game?.favorite ? I18n.tr("Favorited") : I18n.tr("Favorite")
                        tooltipText: root.game?.favorite ? I18n.tr("Remove from favorites") : I18n.tr("Add to favorites")
                        onClicked: Games.setFavorite(root.game, !root.game.favorite)
                    }

                    GroupedAction {
                        id: collect
                        readonly property int collCount: root.game?.collections?.length ?? 0
                        onCollCountChanged: collectPop.restart()
                        SequentialAnimation {
                            id: collectPop
                            NumberAnimation { target: collect; property: "scale"; to: 1.1; duration: 110; easing.type: Easing.OutCubic }
                            NumberAnimation { target: collect; property: "scale"; to: 1.0; duration: 180; easing.type: Easing.OutBack }
                        }
                        KeyNavigation.left: favorite
                        KeyNavigation.right: saves.visible ? saves : (logs.visible ? logs : hide)
                        KeyNavigation.up: back
                        iconName: collCount === 1 ? SettingsData.collectionIcon(root.game.collections[0]) : "collections_bookmark"
                        iconFilled: collCount > 0
                        iconColor: collCount > 0 ? Theme.primary : Theme.surfaceText
                        activeStyle: collCount > 0
                        badgeCount: collCount
                        labelText: collCount > 1 ? I18n.tr("Collections (%1)").arg(collCount) : (collCount === 1 ? root.game.collections[0] : I18n.tr("Collections"))
                        tooltipText: I18n.tr("Collections")
                        onClicked: collections.get().openAt(0, height)
                    }

                    GroupedAction {
                        id: saves
                        visible: !root.game?.launcher
                        KeyNavigation.left: collect
                        KeyNavigation.right: logs.visible ? logs : hide
                        KeyNavigation.up: back
                        iconName: "save"
                        labelText: I18n.tr("Saves")
                        tooltipText: I18n.tr("Saves")
                        onClicked: root.savesRequested()
                    }

                    GroupedAction {
                        id: logs
                        visible: !!root.game?.logs
                        KeyNavigation.left: saves.visible ? saves : collect
                        KeyNavigation.right: hide
                        KeyNavigation.up: back
                        iconName: "description"
                        labelText: I18n.tr("Logs")
                        tooltipText: I18n.tr("Open logs")
                        onClicked: Qt.openUrlExternally(Paths.fileUrl(root.game.logs))
                    }

                    GroupedAction {
                        id: hide
                        KeyNavigation.left: logs.visible ? logs : (saves.visible ? saves : collect)
                        KeyNavigation.right: remove
                        KeyNavigation.up: back
                        iconName: root.game?.hidden ? "visibility" : "visibility_off"
                        labelText: root.game?.hidden ? I18n.tr("Unhide") : I18n.tr("Hide")
                        tooltipText: root.game?.hidden ? I18n.tr("Unhide") : I18n.tr("Hide")
                        onClicked: Games.setHidden(root.game, !root.game.hidden)
                    }

                    GroupedAction {
                        id: remove
                        isLast: true
                        danger: true
                        KeyNavigation.left: hide
                        KeyNavigation.up: back
                        enabled: !root.running
                        iconName: "delete"
                        iconColor: enabled ? Theme.error : Theme.surfaceVariantText
                        labelText: root.game?.launcher ? I18n.tr("Uninstall") : I18n.tr("Remove")
                        tooltipText: root.game?.launcher ? I18n.tr("Uninstall") : I18n.tr("Remove")
                        onClicked: {
                            if (root.game?.launcher)
                                Games.uninstall(root.game);
                            else
                                root.removeRequested();
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: Theme.spacingXL * 2

                move: Transition {
                    enabled: Theme.animationsEnabled
                    NumberAnimation { properties: "x,y"; duration: 260; easing.type: Easing.OutCubic }
                }

                add: Transition {
                    enabled: Theme.animationsEnabled
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                        NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 240; easing.type: Easing.OutCubic }
                    }
                }

                Repeater {
                    model: root.details

                    Column {
                        id: info

                        required property var modelData

                        spacing: Theme.spacingXXS

                        StyledText {
                            text: info.modelData.label
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceTextMedium
                        }

                        Row {
                            spacing: Theme.spacingS

                            PlatformLogo {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: info.modelData.logo === true
                                game: root.game
                            }

                            StyledText {
                                width: Math.min(implicitWidth, body.width)
                                text: info.modelData.value
                                font.pixelSize: Theme.fontSizeLarge
                                elide: Text.ElideMiddle
                                wrapMode: Text.NoWrap
                            }
                        }
                    }
                }
            }
        }
    }

    // Solaris-style two-card fullscreen detail layout (controlled by SettingsData.solarisDetailPanel)
    Item {
        id: solarisView
        visible: SettingsData.solarisDetailPanel
        anchors.fill: parent
        opacity: root.textArrival
        scale: 0.96 + 0.04 * root.textArrival
        transform: Translate { y: (1 - root.textArrival) * 28 }
        onVisibleChanged: {
            if (visible)
                Qt.callLater(() => solarisPlay.forceActiveFocus());
        }
        Component.onCompleted: {
            if (visible)
                Qt.callLater(() => solarisPlay.forceActiveFocus());
        }

        readonly property int yr: {
            const m = (root.game?.releaseDate || "").match(/\b(19|20)\d{2}\b/);
            return m ? parseInt(m[0]) : 0;
        }
        readonly property string metaLine: {
            const parts = [];
            if (yr > 0) parts.push(String(yr));
            if (root.game?.developer) parts.push(root.game.developer);
            return parts.join(" • ");
        }
        readonly property bool hasHLTB: (root.game?.hltbMain ?? 0) > 0 || (root.game?.hltbExtra ?? 0) > 0 || (root.game?.hltbComplete ?? 0) > 0

        function langFlagUrl(name) {
            const k = String(name || "").toLowerCase();
            const base = "../Assets/flags/";
            let cc = "";
            if (k.startsWith("english")) cc = "us";
            else if (k.includes("brazil")) cc = "br";
            else if (k.startsWith("portuguese")) cc = "pt";
            else if (k.includes("traditional chinese")) cc = "tw";
            else if (k.startsWith("simplified chinese") || k.startsWith("chinese")) cc = "cn";
            else if (k.startsWith("spanish")) cc = "es";
            else if (k.startsWith("french")) cc = "fr";
            else if (k.startsWith("german")) cc = "de";
            else if (k.startsWith("italian")) cc = "it";
            else if (k.startsWith("russian")) cc = "ru";
            else if (k.startsWith("japanese")) cc = "jp";
            else if (k.startsWith("korean")) cc = "kr";
            else if (k.startsWith("polish")) cc = "pl";
            else if (k.startsWith("dutch")) cc = "nl";
            else if (k.startsWith("swedish")) cc = "se";
            else if (k.startsWith("turkish")) cc = "tr";
            else if (k.startsWith("czech")) cc = "cz";
            else if (k.startsWith("hungarian")) cc = "hu";
            else if (k.startsWith("norwegian")) cc = "no";
            else if (k.startsWith("danish")) cc = "dk";
            else if (k.startsWith("finnish")) cc = "fi";
            else if (k.startsWith("thai")) cc = "th";
            else if (k.startsWith("ukrainian")) cc = "ua";
            else if (k.startsWith("romanian")) cc = "ro";
            else if (k.startsWith("greek")) cc = "gr";
            else if (k.startsWith("indonesian")) cc = "id";
            else if (k.startsWith("vietnamese")) cc = "vn";
            else if (k.startsWith("arabic")) cc = "ar";
            return cc ? Qt.resolvedUrl(base + cc + ".png").toString() : "";
        }

        function langFlag(name) {
            return String(name || "").slice(0, 2).toUpperCase();
        }

        function libraryBadgeUrl(g) {
            const l = (g?.launcher || "").toLowerCase();
            const base = "../Assets/library-badges/";
            if (l.startsWith("steam:")) return Qt.resolvedUrl(base + "Steam.png").toString();
            if (l.startsWith("epic:")) return Qt.resolvedUrl(base + "Epic.png").toString();
            if (l.startsWith("gog:")) return Qt.resolvedUrl(base + "GOG.png").toString();
            if (l.startsWith("amazon:")) return Qt.resolvedUrl(base + "Amazon Games.png").toString();
            if (l.startsWith("ea:")) return Qt.resolvedUrl(base + "EA app.png").toString();
            if (l.startsWith("ubisoft:")) return Qt.resolvedUrl(base + "Ubisoft Connect.png").toString();
            if (l.startsWith("battlenet:")) return Qt.resolvedUrl(base + "Battle.net.png").toString();
            if (l.startsWith("psn:")) return Qt.resolvedUrl(base + "PlayStation.png").toString();
            if (l.startsWith("itchio:")) return Qt.resolvedUrl(base + "itch.io.png").toString();
            if (l.startsWith("humble:")) return Qt.resolvedUrl(base + "Humble.png").toString();
            return "";
        }

        // Hosted persistently in MainWindow when Solaris detail panel is enabled (zero reload on transition).
        GameTitle {
            visible: false
            anchors.left: parent.left
            anchors.leftMargin: Math.round(parent.width * 0.10)
            anchors.top: parent.top
            anchors.topMargin: Math.round(parent.height * 0.13)
            width: Math.min(parent.width * 0.36, 720)
            logoHeight: Math.max(110, Math.min(280, Math.round(parent.height * 0.28)))
            game: root.game
        }

        // Top-right Age Rating badge (when available)
        Rectangle {
            readonly property string ageText: {
                const raw = String(root.game?.ageRating ?? "").trim();
                if (!raw) return "";
                const low = raw.toLowerCase();
                if (low.includes("adults") || low === "ao") return "18";
                if (low.includes("mature") || low === "m") return "17";
                if (low.includes("teen") || low === "t") return "13";
                if (low.includes("everyone 10") || low === "e10+" || low === "e10") return "10";
                if (low.includes("early childhood") || low === "ec" || low.includes("everyone") || low === "e") return "3";
                if (low.includes("pending") || low === "rp") return "";
                const m = raw.match(/\d+/);
                return m ? m[0] : "";
            }
            readonly property int ageNum: parseInt(ageText) || 0
            visible: ageText !== ""
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: root.sideInset
            anchors.topMargin: Math.max(root.topInset, Theme.spacingL)
            width: Math.max(40, fsAgeLabel.implicitWidth + 16)
            height: 40
            radius: 8
            color: {
                if (ageNum >= 17) return "#ff4d4f";
                if (ageNum >= 15) return "#ff8c2a";
                if (ageNum >= 10) return "#ffcc33";
                return "#66cc33";
            }

            StyledText {
                id: fsAgeLabel
                anchors.centerIn: parent
                text: parent.ageText
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Bold
                color: "#111111"
            }
        }

        // Two-card main row (Left: cover + stats + achievements + actions + desc | Right: hero media)
        Row {
            id: solarisCards
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: solarisBottom.top
            anchors.leftMargin: root.sideInset
            anchors.rightMargin: root.sideInset
            anchors.bottomMargin: Theme.spacingM
            height: Math.min(430, Math.max(320, parent.height * 0.48))
            spacing: Theme.spacingL

            // LEFT INFO CARD
            Rectangle {
                id: leftInfoCard
                width: Math.round((solarisCards.width - solarisCards.spacing) * 0.50)
                height: solarisCards.height
                radius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
                color: Theme.withAlpha(Theme.surfaceContainer, (SettingsData.fsUiTransparency ?? 65) / 100)
                border.width: 1
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
                clip: false

                Column {
                    id: leftCardCol
                    anchors.fill: parent
                    anchors.margins: Theme.spacingL
                    spacing: Theme.spacingM

                    Row {
                        id: topInfoRow
                        width: leftCardCol.width
                        height: Math.max(256, leftCardCol.height - 62)
                        spacing: Theme.spacingL

                        // Portrait cover (scaled up to balance smaller 2-line description)
                        ClippingRectangle {
                            width: Math.round(topInfoRow.height * 0.68)
                            height: topInfoRow.height
                            radius: SettingsData.fsCoverRadius ?? Theme.cornerRadiusM
                            color: Theme.surfaceContainerHigh

                            GameArt {
                                anchors.fill: parent
                                game: root.game
                                kind: "grid"
                                iconSize: 64
                            }
                        }

                        // Metadata + stats + achievements + buttons (fixed anchored slots — no vertical jumping!)
                        Column {
                            id: infoCol
                            width: Math.max(120, topInfoRow.width - Math.round(topInfoRow.height * 0.68) - Theme.spacingL)
                            spacing: Theme.spacingM

                            StyledText {
                                width: infoCol.width
                                height: 28
                                verticalAlignment: Text.AlignVCenter
                                text: root.game?.name ?? ""
                                font.pixelSize: Theme.fontSizeLarge + 2
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                            }

                            // Fixed slot for Year • Developer (never collapses)
                            StyledText {
                                width: infoCol.width
                                height: 18
                                verticalAlignment: Text.AlignVCenter
                                opacity: solarisView.metaLine !== "" ? 1 : 0
                                text: solarisView.metaLine
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                                elide: Text.ElideRight
                            }

                            // Fixed slot for Metacritic score + genre pills
                            Item {
                                width: infoCol.width
                                height: 24
                                Flow {
                                    anchors.fill: parent
                                    spacing: 6

                                    Rectangle {
                                        readonly property int sc: root.game?.rating ?? 0
                                        visible: sc > 0
                                        width: 28
                                        height: 22
                                        radius: 5
                                        color: sc >= 75 ? "#66cc33" : (sc >= 50 ? "#ffcc33" : "#ff4d4f")
                                        StyledText {
                                            anchors.centerIn: parent
                                            text: String(parent.sc)
                                            font.pixelSize: 11
                                            font.weight: Font.Bold
                                            color: "#111111"
                                        }
                                    }

                                    Repeater {
                                        model: (root.game?.genres ?? []).slice(0, 3)
                                        Rectangle {
                                            required property string modelData
                                            width: gTxt.implicitWidth + 14
                                            height: 22
                                            radius: 5
                                            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                                            StyledText {
                                                id: gTxt
                                                anchors.centerIn: parent
                                                text: parent.modelData
                                                font.pixelSize: 11
                                                color: Theme.surfaceText
                                            }
                                        }
                                    }
                                }
                            }

                            // Fixed slot for bigger clickable localization flags (opens CheckLocalizations-style popup)
                            Rectangle {
                                id: solarisLangRow
                                readonly property bool hasLangs: (root.game?.languages?.length ?? 0) > 0
                                readonly property bool hovered: langMouse.containsMouse || activeFocus
                                width: Math.max(24, Math.min(infoCol.width, langFlagsRow.implicitWidth))
                                height: 24
                                radius: 5
                                opacity: hasLangs ? 1 : 0
                                activeFocusOnTab: hasLangs
                                color: "transparent"

                                Rectangle {
                                    visible: opacity > 0.01
                                    opacity: solarisLangRow.activeFocus ? 1 : 0
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    color: "transparent"
                                    radius: Math.min(18, Math.round((SettingsData.fsCornerRadius ?? 16) * 0.5)) + 3
                                    border.width: 2
                                    border.color: Theme.focusRingColor
                                    Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                }

                                KeyNavigation.up: back
                                KeyNavigation.down: achBox.t > 0 ? achBox : solarisPlay
                                Keys.onReturnPressed: event => { if (hasLangs) root.openLangMenu(); event.accepted = true; }
                                Keys.onSpacePressed: event => { if (hasLangs) root.openLangMenu(); event.accepted = true; }

                                Row {
                                    id: langFlagsRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    spacing: 6
                                    Repeater {
                                        model: (root.game?.languages ?? []).slice(0, 8)
                                        Rectangle {
                                            id: flagChip
                                            required property string modelData
                                            readonly property string flagUrl: solarisView.langFlagUrl(modelData)
                                            width: 27
                                            height: 18
                                            radius: 3
                                            clip: true
                                            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                                            Image {
                                                anchors.fill: parent
                                                source: flagChip.flagUrl
                                                visible: flagChip.flagUrl !== ""
                                                fillMode: Image.PreserveAspectCrop
                                                smooth: true
                                            }
                                            StyledText {
                                                anchors.centerIn: parent
                                                visible: flagChip.flagUrl === ""
                                                text: solarisView.langFlag(flagChip.modelData)
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                                color: Theme.surfaceText
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: langMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: solarisLangRow.hasLangs
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.openLangMenu()
                                }
                            }

                            // 3-4 Stat boxes (enlarged to match reference ss2)
                            Row {
                                id: statRow
                                width: infoCol.width
                                spacing: 6

                                Repeater {
                                    model: [
                                        { "lbl": I18n.tr("Time Played"), "val": root.game ? Games.playtime(root.game) : "—" },
                                        { "lbl": I18n.tr("Last Played"), "val": root.game ? Games.lastPlayed(root.game) : "—" },
                                        { "lbl": I18n.tr("Status"), "val": (root.game?.collections?.length ?? 0) > 0 ? root.game.collections[0] : I18n.tr("Not started") },
                                        ...(Games.sizeLabel(root.game) !== "" ? [{ "lbl": Games.sizeTitle(root.game), "val": Games.sizeLabel(root.game) }] : [])
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property int cnt: Games.sizeLabel(root.game) !== "" ? 4 : 3
                                        width: (statRow.width - (cnt - 1) * 6) / cnt
                                        height: 58
                                        radius: Math.min(16, Math.round((SettingsData.fsCornerRadius ?? 16) * 0.55))
                                        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
                                        border.width: 1
                                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 10
                                            spacing: 3
                                            StyledText {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData.lbl
                                                font.pixelSize: 11
                                                color: Theme.surfaceVariantText
                                                elide: Text.ElideRight
                                            }
                                            StyledText {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData.val
                                                font.pixelSize: Theme.fontSizeSmall + 1
                                                font.weight: Font.DemiBold
                                                color: Theme.surfaceText
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }
                            }

                            // Bigger clickable Achievements progress card (Hollow Knight ss2 style; fixed slot!)
                            Rectangle {
                                id: achBox
                                readonly property int u: root.game?.achievementsUnlocked ?? 0
                                readonly property int t: root.game?.achievementsTotal ?? 0
                                readonly property int p: t > 0 ? Math.round((u / t) * 100) : 0
                                readonly property bool hovered: achMouse.containsMouse || activeFocus
                                width: infoCol.width
                                height: 56
                                radius: Math.min(18, Math.round((SettingsData.fsCornerRadius ?? 16) * 0.65))
                                opacity: t > 0 ? 1 : 0.42
                                activeFocusOnTab: t > 0
                                color: hovered && t > 0
                                    ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.88)
                                    : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
                                border.width: activeFocus ? Theme.currentRingWidth : 1
                                border.color: activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, hovered && t > 0 ? 0.75 : 0.45)

                                Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 130 } }

                                KeyNavigation.up: solarisLangRow.hasLangs ? solarisLangRow : back
                                KeyNavigation.down: solarisPlay
                                Keys.onReturnPressed: event => { if (t > 0) root.openAchMenu(); event.accepted = true; }
                                Keys.onSpacePressed: event => { if (t > 0) root.openAchMenu(); event.accepted = true; }

                                Column {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    spacing: 8
                                    Item {
                                        width: parent.width
                                        height: 18
                                        Row {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 6
                                            DIcon {
                                                name: "emoji_events"
                                                size: 16
                                                color: "#f5c451"
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            StyledText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: achBox.t > 0 ? I18n.tr("Achievements: %1 / %2").arg(achBox.u).arg(achBox.t) : I18n.tr("No achievements")
                                                font.pixelSize: Theme.fontSizeSmall + 1
                                                font.weight: Font.DemiBold
                                                color: Theme.surfaceText
                                            }
                                        }
                                        StyledText {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: achBox.t > 0
                                            text: "(" + achBox.p + "%)"
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.Medium
                                            color: Theme.surfaceVariantText
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: 8
                                        radius: 4
                                        color: Theme.withAlpha(Theme.outlineVariant, 0.42)
                                        Rectangle {
                                            width: parent.width * Math.max(0, Math.min(1, achBox.p / 100))
                                            height: parent.height
                                            radius: 4
                                            color: "#f5c451"
                                            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: achMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: achBox.t > 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.openAchMenu()
                                }
                            }

                            // Same pill gap used between Sort & Downloads buttons in LibraryToolbar
                            Row {
                                spacing: Theme.spacingM
                                Row {
                                    spacing: Theme.groupedListGap ?? 4
                                    PlayButton {
                                        id: solarisPlay
                                        focus: solarisView.visible
                                        game: root.game
                                        selectedDlcs: root.selectedDlcs
                                        groupRight: root.hasDlcBtn
                                        minimumWidth: 120
                                        buttonHeight: 38
                                        KeyNavigation.up: achBox.t > 0 ? achBox : back
                                        KeyNavigation.right: root.hasDlcBtn ? solarisDlcBtn : solarisFav
                                        KeyNavigation.down: solarisDesc
                                    }

                                    GroupedAction {
                                        id: solarisDlcBtn
                                        visible: root.hasDlcBtn
                                        isLast: true
                                        keepInnerShape: false
                                        alwaysExpanded: false
                                        height: 38
                                        iconName: "extension"
                                        iconSize: 18
                                        iconColor: (solarisPlay.variant === "filled") ? Theme.primaryText : Theme.surfaceText
                                        activeStyle: true
                                        activeColor: (solarisPlay.variant === "filled") ? Theme.primary : Theme.surfaceContainerHighest
                                        labelText: ""
                                        tooltipText: I18n.tr("DLC")
                                        border.width: 0
                                        transform: Translate {
                                            x: (solarisPlay.visualFocus || solarisDlcBtn.activeFocus) ? 5 : 0
                                            Behavior on x { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        }
                                        KeyNavigation.up: achBox.t > 0 ? achBox : back
                                        KeyNavigation.left: solarisPlay
                                        KeyNavigation.right: solarisFav
                                        KeyNavigation.down: solarisDesc
                                        onClicked: root.openDlcMenu()
                                    }
                                }
                                Row {
                                    spacing: Theme.groupedListGap ?? 4
                                    GroupedAction {
                                        id: solarisFav
                                        isFirst: true
                                        height: 38
                                        iconName: "favorite"
                                        iconFilled: root.game?.favorite === true
                                        iconColor: root.game?.favorite ? Theme.primary : Theme.surfaceText
                                        activeStyle: root.game?.favorite === true
                                        labelText: root.game?.favorite ? I18n.tr("Favorited") : I18n.tr("Favorite")
                                        border.width: 1
                                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.55)
                                        KeyNavigation.up: achBox.t > 0 ? achBox : back
                                        KeyNavigation.left: root.hasDlcBtn ? solarisDlcBtn : solarisPlay
                                        KeyNavigation.right: solarisColl
                                        KeyNavigation.down: solarisDesc
                                        onClicked: if (root.game) Games.setFavorite(root.game, !root.game.favorite)
                                    }
                                    // Inline auto-expanding Collections button (morphs seamlessly upward just like More & Sort!)
                                    Item {
                                        id: solarisCollSlot
                                        width: 38
                                        height: 38
                                        z: solarisColl.expanded ? 62 : 1

                                        Rectangle {
                                            id: solarisColl
                                            property bool _hoverLatched: false
                                            readonly property bool expanded: _hoverLatched || activeFocus
                                            readonly property real targetH: collCol.implicitHeight + Theme.spacingS * 2
                                            readonly property bool hasAny: (root.game?.collections?.length ?? 0) > 0
                                            readonly property var collItems: {
                                                const cur = root.game?.collections ?? [];
                                                const list = (Games.allCollections ?? Games.collections ?? []).map(name => ({
                                                    "kind": "toggle",
                                                    "name": name,
                                                    "checked": cur.indexOf(name) >= 0
                                                }));
                                                list.push({ "kind": "new", "name": I18n.tr("New collection…"), "checked": false });
                                                return list;
                                            }
                                            property int collCursor: 0

                                            onActiveFocusChanged: {
                                                if (activeFocus)
                                                    collCursor = Math.max(0, collItems.length - 1);
                                            }

                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: expanded ? 228 : 38
                                            height: expanded ? targetH : 38
                                            topLeftRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 6
                                            bottomLeftRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 6
                                            topRightRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 6
                                            bottomRightRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 6
                                            color: expanded
                                                ? Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.84, (SettingsData.fsUiTransparency ?? 66) / 100))
                                                : (hasAny ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72))
                                            border.width: 1
                                            border.color: expanded ? (Theme.outlineMedium ?? Theme.outlineVariant) : Theme.withAlpha(Theme.outlineVariant, 0.55)
                                            clip: true
                                            activeFocusOnTab: true

                                            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                            Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                                            HoverHandler {
                                                id: collHover
                                                onHoveredChanged: {
                                                    if (hovered) {
                                                        collCollapseTimer.stop();
                                                        solarisColl._hoverLatched = true;
                                                        solarisColl.collCursor = Math.max(0, solarisColl.collItems.length - 1);
                                                    } else {
                                                        collCollapseTimer.restart();
                                                    }
                                                }
                                            }
                                            Timer {
                                                id: collCollapseTimer
                                                interval: 220
                                                repeat: false
                                                onTriggered: if (!collHover.hovered) solarisColl._hoverLatched = false
                                            }

                                            Rectangle {
                                                visible: solarisColl.activeFocus && !solarisColl.expanded
                                                anchors.fill: parent
                                                anchors.margins: -3
                                                color: "transparent"
                                                radius: 9
                                                border.width: 2
                                                border.color: Theme.focusRingColor
                                            }

                                            KeyNavigation.up: achBox.t > 0 ? achBox : (solarisLangRow.hasLangs ? solarisLangRow : back)
                                            KeyNavigation.left: solarisFav
                                            KeyNavigation.right: solarisMore
                                            KeyNavigation.down: solarisDesc
                                            Keys.onUpPressed: event => {
                                                const n = solarisColl.collItems.length;
                                                if (n > 0) solarisColl.collCursor = (solarisColl.collCursor - 1 + n) % n;
                                                SoundService.playNav();
                                                event.accepted = true;
                                            }
                                            Keys.onDownPressed: event => {
                                                const n = solarisColl.collItems.length;
                                                if (n > 0) solarisColl.collCursor = (solarisColl.collCursor + 1) % n;
                                                SoundService.playNav();
                                                event.accepted = true;
                                            }
                                            function activateCollItem(idx) {
                                                const it = collItems[idx];
                                                if (!it) return;
                                                if (it.kind === "new") {
                                                    _hoverLatched = false;
                                                    root.collectionRequested();
                                                } else if (root.game) {
                                                    Games.toggleCollection(root.game, it.name);
                                                }
                                                SoundService.playActivate();
                                            }
                                            Keys.onReturnPressed: event => {
                                                solarisColl.activateCollItem(solarisColl.collCursor);
                                                event.accepted = true;
                                            }
                                            Keys.onSpacePressed: event => {
                                                solarisColl.activateCollItem(solarisColl.collCursor);
                                                event.accepted = true;
                                            }
                                            Keys.onEscapePressed: event => {
                                                solarisColl._hoverLatched = false;
                                                solarisFav.forceActiveFocus();
                                                event.accepted = true;
                                            }

                                            DIcon {
                                                anchors.centerIn: parent
                                                name: "collections_bookmark"
                                                filled: solarisColl.hasAny
                                                size: 18
                                                color: solarisColl.hasAny ? Theme.primary : Theme.surfaceText
                                                opacity: solarisColl.expanded ? 0 : 1
                                                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 120 } }
                                            }

                                            Column {
                                                id: collCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: Theme.spacingS
                                                spacing: Theme.groupedListGap ?? 4
                                                opacity: solarisColl.expanded ? 1 : 0
                                                visible: opacity > 0.01
                                                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                                                Repeater {
                                                    model: solarisColl.collItems
                                                    Rectangle {
                                                        id: cRow
                                                        required property var modelData
                                                        required property int index
                                                        readonly property bool isFirst: index === 0
                                                        readonly property bool isLast: index === solarisColl.collItems.length - 1
                                                        readonly property real rOut: Theme.groupedListOuterRadius ?? 12
                                                        readonly property real rIn: Theme.groupedListInnerRadius ?? 4
                                                        readonly property bool cursorOn: solarisColl.activeFocus && solarisColl.collCursor === index
                                                        readonly property bool rowHot: cRowMouse.containsMouse || cursorOn

                                                        width: collCol.width
                                                        height: 36
                                                        topLeftRadius: (isFirst || rowHot) ? rOut : rIn
                                                        topRightRadius: (isFirst || rowHot) ? rOut : rIn
                                                        bottomLeftRadius: (isLast || rowHot) ? rOut : rIn
                                                        bottomRightRadius: (isLast || rowHot) ? rOut : rIn
                                                        color: rowHot
                                                            ? Theme.withAlpha(Theme.primary, 0.28)
                                                            : (modelData.checked ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.90))
                                                        border.width: cursorOn ? 2 : 1
                                                        border.color: cursorOn ? Theme.focusRingColor : (modelData.checked ? Theme.withAlpha(Theme.primary, 0.72) : Theme.withAlpha(Theme.outlineVariant, 0.6))

                                                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 120 } }

                                                        Row {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: Theme.spacingM
                                                            anchors.rightMargin: Theme.spacingM
                                                            spacing: Theme.spacingS

                                                            DIcon {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                name: cRow.modelData.kind === "new" ? "add" : (cRow.modelData.checked ? "check_box" : "check_box_outline_blank")
                                                                size: 16
                                                                color: cRow.modelData.checked || cRow.rowHot ? Theme.primary : Theme.surfaceVariantText
                                                            }
                                                            StyledText {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: Math.max(0, parent.width - 28)
                                                                text: cRow.modelData.name
                                                                font.pixelSize: Theme.fontSizeSmall
                                                                font.weight: cRow.rowHot || cRow.modelData.checked ? Font.DemiBold : Font.Normal
                                                                color: cRow.rowHot ? Theme.primary : Theme.surfaceText
                                                                elide: Text.ElideRight
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: cRowMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            enabled: solarisColl.expanded
                                                            cursorShape: Qt.PointingHandCursor
                                                            onEntered: solarisColl.collCursor = cRow.index
                                                            onClicked: solarisColl.activateCollItem(cRow.index)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    // Inline auto-expanding More button (morphs seamlessly upward just like Sort — no separate popup!)
                                    Item {
                                        id: solarisMoreSlot
                                        width: 38
                                        height: 38
                                        z: solarisMore.expanded ? 60 : 1
                                        // Push 3-dot button clear of expanded Collections card so it always stays visible!
                                        transform: Translate {
                                            x: solarisColl.expanded ? (228 - 38) : 0
                                            Behavior on x { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                        }

                                        Rectangle {
                                            id: solarisMore
                                            property bool _hoverLatched: false
                                            readonly property bool expanded: _hoverLatched || activeFocus
                                            readonly property real targetH: moreCol.implicitHeight + Theme.spacingS * 2
                                            readonly property real outerR: height / 2
                                            readonly property real innerR: 6

                                            onActiveFocusChanged: {
                                                if (activeFocus) {
                                                    for (let i = root.moreMenuItems.length - 1; i >= 0; i--) {
                                                        if (root.moreMenuItems[i].enabled) {
                                                            root.moreCursor = i;
                                                            break;
                                                        }
                                                    }
                                                }
                                            }

                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: expanded ? 228 : 38
                                            height: expanded ? targetH : 38
                                            topLeftRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : innerR
                                            bottomLeftRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : innerR
                                            topRightRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 19
                                            bottomRightRadius: expanded ? (SettingsData.fsCornerRadius ?? 16) : 19
                                            color: expanded
                                                ? Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.82, (SettingsData.fsUiTransparency ?? 66) / 100))
                                                : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
                                            border.width: 1
                                            border.color: expanded ? (Theme.outlineMedium ?? Theme.outlineVariant) : Theme.withAlpha(Theme.outlineVariant, 0.55)
                                            clip: true
                                            activeFocusOnTab: true

                                            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                            Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                                            // Passive HoverHandler + debounce prevents hover flicker
                                            HoverHandler {
                                                id: moreHover
                                                onHoveredChanged: {
                                                    if (hovered) {
                                                        moreCollapseTimer.stop();
                                                        solarisMore._hoverLatched = true;
                                                    } else {
                                                        moreCollapseTimer.restart();
                                                    }
                                                }
                                            }
                                            Timer {
                                                id: moreCollapseTimer
                                                interval: 220
                                                repeat: false
                                                onTriggered: if (!moreHover.hovered) solarisMore._hoverLatched = false
                                            }

                                            // Crisp outer focus ring when collapsed & focused
                                            Rectangle {
                                                visible: solarisMore.activeFocus && !solarisMore.expanded
                                                anchors.fill: parent
                                                anchors.margins: -3
                                                color: "transparent"
                                                topLeftRadius: solarisMore.topLeftRadius + 3
                                                bottomLeftRadius: solarisMore.bottomLeftRadius + 3
                                                topRightRadius: solarisMore.topRightRadius + 3
                                                bottomRightRadius: solarisMore.bottomRightRadius + 3
                                                border.width: Math.max(2, Theme.currentRingWidth)
                                                border.color: Theme.focusRingColor
                                            }

                                            KeyNavigation.left: solarisColl
                                            KeyNavigation.down: solarisDesc
                                            Keys.onUpPressed: event => { root.handleMoreMenu("up"); event.accepted = true; }
                                            Keys.onDownPressed: event => { root.handleMoreMenu("down"); event.accepted = true; }
                                            Keys.onReturnPressed: event => { root.handleMoreMenu("accept"); event.accepted = true; }
                                            Keys.onSpacePressed: event => { root.handleMoreMenu("accept"); event.accepted = true; }
                                            Keys.onEscapePressed: event => {
                                                solarisMore._hoverLatched = false;
                                                solarisColl.forceActiveFocus();
                                                event.accepted = true;
                                            }

                                            // Collapsed 3-dot icon
                                            DIcon {
                                                anchors.centerIn: parent
                                                name: "more_horiz"
                                                size: 18
                                                color: Theme.surfaceText
                                                opacity: solarisMore.expanded ? 0 : 1
                                                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 120 } }
                                            }

                                            // Expanded inline segmented menu rows (matching Sort card!)
                                            Column {
                                                id: moreCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: Theme.spacingS
                                                spacing: Theme.groupedListGap ?? 4
                                                opacity: solarisMore.expanded ? 1 : 0
                                                visible: opacity > 0.01
                                                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                                                Repeater {
                                                    model: root.moreMenuItems
                                                    Rectangle {
                                                        id: moreRow
                                                        required property var modelData
                                                        required property int index
                                                        readonly property bool isFirst: index === 0
                                                        readonly property bool isLast: index === root.moreMenuItems.length - 1
                                                        readonly property real rOut: Theme.groupedListOuterRadius ?? 12
                                                        readonly property real rIn: Theme.groupedListInnerRadius ?? 4
                                                        readonly property bool cursorOn: solarisMore.activeFocus && root.moreCursor === index && modelData.enabled
                                                        readonly property bool rowHot: (moreRowMouse.containsMouse || cursorOn) && modelData.enabled

                                                        width: moreCol.width
                                                        height: 36
                                                        topLeftRadius: (isFirst || rowHot) ? rOut : rIn
                                                        topRightRadius: (isFirst || rowHot) ? rOut : rIn
                                                        bottomLeftRadius: (isLast || rowHot) ? rOut : rIn
                                                        bottomRightRadius: (isLast || rowHot) ? rOut : rIn
                                                        color: rowHot
                                                            ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.primary, 0.28))
                                                            : Theme.withAlpha(Theme.surfaceContainerHighest, 0.90)
                                                        border.width: cursorOn ? 2 : 1
                                                        border.color: cursorOn ? (modelData.danger ? Theme.error : Theme.focusRingColor) : Theme.withAlpha(Theme.outlineVariant, 0.6)
                                                        opacity: modelData.enabled ? 1 : 0.45

                                                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 120 } }

                                                        Row {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: Theme.spacingM
                                                            anchors.rightMargin: Theme.spacingM
                                                            spacing: Theme.spacingS

                                                            DIcon {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                name: moreRow.modelData.icon
                                                                filled: moreRow.rowHot
                                                                size: 16
                                                                color: moreRow.modelData.danger ? Theme.error : (moreRow.rowHot ? Theme.primary : Theme.surfaceVariantText)
                                                            }

                                                            StyledText {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: Math.max(0, parent.width - 16 - Theme.spacingS * 2)
                                                                text: moreRow.modelData.text
                                                                font.pixelSize: Theme.fontSizeSmall
                                                                font.weight: moreRow.rowHot ? Font.DemiBold : Font.Normal
                                                                color: moreRow.modelData.danger ? Theme.error : (moreRow.rowHot ? Theme.primary : Theme.surfaceText)
                                                                elide: Text.ElideRight
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: moreRowMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            enabled: moreRow.modelData.enabled && solarisMore.expanded
                                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                            onEntered: root.moreCursor = moreRow.index
                                                            onClicked: {
                                                                const fn = moreRow.modelData.run;
                                                                solarisMore._hoverLatched = false;
                                                                SoundService.playActivate();
                                                                if (fn) fn();
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Compact 2-line description (click or Enter/A to open 60% reader overlay)
                    Rectangle {
                        id: solarisDesc
                        width: leftCardCol.width
                        height: 46
                        radius: Math.min(14, Math.round((SettingsData.fsCornerRadius ?? 16) * 0.45))
                        opacity: root.game?.description ? 1 : 0
                        activeFocusOnTab: !!root.game?.description
                        color: activeFocus ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.5) : "transparent"
                        border.width: activeFocus ? Theme.currentRingWidth : 0
                        border.color: Theme.focusRingColor
                        KeyNavigation.up: solarisPlay
                        Keys.onReturnPressed: event => { if (root.game?.description) root.openDescModal(solarisDesc); event.accepted = true; }
                        Keys.onSpacePressed: event => { if (root.game?.description) root.openDescModal(solarisDesc); event.accepted = true; }

                        StyledText {
                            id: solarisDescTxt
                            anchors.fill: parent
                            anchors.margins: 4
                            text: root.game?.description ?? ""
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            lineHeight: 1.25
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !!root.game?.description
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.openDescModal(solarisDesc)
                        }
                    }
                }
            }

            // RIGHT INTERACTIVE MEDIA VIEWER CARD (trailers & screenshots; Left/Right or [/] cycles, Enter/click expands)
            Item {
                id: solarisMediaSlot
                width: Math.round((solarisCards.width - solarisCards.spacing) * 0.50)
                height: solarisCards.height

                // Smooth outer focus ring matching all other Solaris cards
                Rectangle {
                    visible: opacity > 0.01
                    opacity: solarisMediaCard.activeFocus ? 1 : 0
                    anchors.fill: parent
                    anchors.margins: -3
                    z: 5
                    color: "transparent"
                    radius: (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) + 3
                    border.width: 2
                    border.color: Theme.focusRingColor
                    Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }

                ClippingRectangle {
                    id: solarisMediaCard
                    anchors.fill: parent
                    radius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
                    color: Theme.withAlpha(Theme.surfaceContainer, (SettingsData.fsUiTransparency ?? 65) / 100)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
                    activeFocusOnTab: false

                    readonly property var curItem: root.mediaItems[root.mediaIndex] ?? null
                    readonly property string curThumb: curItem ? (curItem.local ? Paths.fileUrl(curItem.thumb) : (curItem.thumb || curItem.url)) : ""
                    readonly property bool isVideo: curItem?.type === "video"

                    HoverHandler { id: mediaHover }

                    // Fallback local hero when mediaItems empty
                    GameArt {
                        anchors.fill: parent
                        visible: !solarisMediaCard.curItem
                        game: root.game
                        kind: "hero"
                        iconSize: 80
                    }

                    Image {
                        id: mediaPreviewImg
                        anchors.fill: parent
                        visible: !!solarisMediaCard.curItem
                        source: solarisMediaCard.curThumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        opacity: 1
                        scale: 1
                        NumberAnimation { id: mediaCardFadeAnim; target: mediaPreviewImg; property: "opacity"; from: 0.25; to: 1; duration: 220; easing.type: Easing.OutCubic }
                        NumberAnimation { id: mediaCardScaleAnim; target: mediaPreviewImg; property: "scale"; from: 1.04; to: 1; duration: 280; easing.type: Easing.OutCubic }
                    }

                    // Inline auto-playing muted preview when the active media item is a trailer
                    VideoOutput {
                        id: inlineVideoOut
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: solarisMediaCard.isVideo && !root.mediaMenuOpen && inlineMediaPlayer.hasVideo
                        opacity: inlineMediaPlayer.hasVideo ? 1 : 0
                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }

                    MediaPlayer {
                        id: inlineMediaPlayer
                        videoOutput: inlineVideoOut
                        loops: MediaPlayer.Infinite
                        autoPlay: true
                        audioOutput: AudioOutput { muted: true; volume: 0 }
                        onMediaStatusChanged: {
                            if (root.visible && solarisView.visible && !root.mediaMenuOpen && solarisMediaCard.isVideo &&
                                (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)) {
                                play();
                            }
                        }
                    }

                    // Subtle dark scrim on hover/video for legibility
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.withAlpha("#000000", solarisMediaCard.isVideo && !inlineMediaPlayer.hasVideo ? 0.24 : (mediaHover.hovered ? 0.14 : 0))
                        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 150 } }
                    }

                    // Center play badge while trailer preview is buffering (hides once video frames render)
                    Rectangle {
                        visible: solarisMediaCard.isVideo && !inlineMediaPlayer.hasVideo
                        anchors.centerIn: parent
                        width: 58
                        height: 58
                        radius: 29
                        color: Theme.withAlpha("#000000", 0.62)
                        border.width: 2
                        border.color: "#ffffff"
                        DIcon {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: 2
                            name: "play_arrow"
                            filled: true
                            size: 32
                            color: "#ffffff"
                        }
                    }

                    // Trailer title chip (bottom-left)
                    Rectangle {
                        visible: solarisMediaCard.isVideo && !!(solarisMediaCard.curItem?.title)
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Theme.spacingM
                        height: 26
                        width: Math.min(parent.width - 110, mvTitleTxt.implicitWidth + 20)
                        radius: 13
                        color: Theme.withAlpha("#000000", 0.65)
                        StyledText {
                            id: mvTitleTxt
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 16)
                            text: solarisMediaCard.curItem?.title ?? ""
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: "#ffffff"
                            elide: Text.ElideRight
                        }
                    }

                    // Switch + Expand hint + Counter pill (bottom-right) — always visible without moving selector here
                    Row {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: Theme.spacingM
                        spacing: 6
                        z: 2

                        Rectangle {
                            visible: root.mediaItems.length > 0
                            height: 24
                            width: mediaHintRow.implicitWidth + 14
                            radius: 12
                            color: Theme.withAlpha("#000000", 0.62)
                            Row {
                                id: mediaHintRow
                                anchors.centerIn: parent
                                spacing: 5

                                Row {
                                    visible: root.mediaItems.length > 1
                                    spacing: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    PadButton {
                                        visible: Gamepad.hinting
                                        button: "previous"
                                        size: 16
                                        tint: "#ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    PadButton {
                                        visible: Gamepad.hinting
                                        button: "next"
                                        size: 16
                                        tint: "#ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        visible: !Gamepad.hinting
                                        text: "[ / ]"
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: "#f0ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: I18n.tr("Switch")
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: "#ccffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                Rectangle {
                                    visible: root.mediaItems.length > 1
                                    width: 1
                                    height: 12
                                    color: "#55ffffff"
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Row {
                                    spacing: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    PadButton {
                                        visible: Gamepad.hinting
                                        button: "menu"
                                        size: 16
                                        tint: "#ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        visible: !Gamepad.hinting
                                        text: "E"
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: "#f0ffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: I18n.tr("Expand")
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: "#ccffffff"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.mediaItems.length > 1
                            height: 24
                            width: mediaCountTxt.implicitWidth + 16
                            radius: 12
                            color: Theme.withAlpha("#000000", 0.62)
                            StyledText {
                                id: mediaCountTxt
                                anchors.centerIn: parent
                                text: (root.mediaIndex + 1) + " / " + root.mediaItems.length
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                            }
                        }
                    }

                    // Prev / Next arrow pills (visible on hover/focus when > 1 item)
                    Rectangle {
                        visible: root.mediaItems.length > 1 && opacity > 0.01
                        opacity: (mediaHover.hovered || solarisMediaCard.activeFocus) ? 1 : 0
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: Theme.spacingS
                        width: 34; height: 34; radius: 17
                        z: 3
                        color: Theme.withAlpha("#000000", 0.62)
                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }
                        DIcon { anchors.centerIn: parent; name: "chevron_left"; size: 22; color: "#ffffff" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMedia(-1) }
                    }
                    Rectangle {
                        visible: root.mediaItems.length > 1 && opacity > 0.01
                        opacity: (mediaHover.hovered || solarisMediaCard.activeFocus) ? 1 : 0
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: Theme.spacingS
                        width: 34; height: 34; radius: 17
                        z: 3
                        color: Theme.withAlpha("#000000", 0.62)
                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }
                        DIcon { anchors.centerIn: parent; name: "chevron_right"; size: 22; color: "#ffffff" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMedia(1) }
                    }

                    // Click to expand full media viewer
                    MouseArea {
                        anchors.fill: parent
                        z: 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openMediaMenu()
                    }
                }
            }
        }

        // Bottom strip: HowLongToBeat pill (left) + Store logo badge (right)
        Item {
            id: solarisBottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.sideInset
            anchors.rightMargin: root.sideInset
            anchors.bottomMargin: Theme.spacingL + Gamepad.hintsHeight
            height: 38

            // Bottom-left HowLongToBeat logo + individual two-tone pills
            Row {
                id: hltbStrip
                visible: solarisView.hasHLTB
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                function fmtHours(h) {
                    const r = Math.round((h || 0) * 10) / 10;
                    return (r % 1 === 0 ? r.toFixed(0) : r.toFixed(1)) + "h";
                }

                // Official HLTB service icon (theme-aware)
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 24
                    Image {
                        id: hltbLogoImg
                        anchors.fill: parent
                        source: Qt.resolvedUrl("../Assets/logos/hltb.png")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }
                    MultiEffect {
                        anchors.fill: hltbLogoImg
                        source: hltbLogoImg
                        colorization: 1.0
                        colorizationColor: Theme.surfaceText
                    }
                }

                Repeater {
                    model: [
                        ...(root.game?.hltbMain > 0 ? [{ "lbl": I18n.tr("Main story"), "val": hltbStrip.fmtHours(root.game.hltbMain), "col": "#59a9ff" }] : []),
                        ...(root.game?.hltbExtra > 0 ? [{ "lbl": I18n.tr("Main + extra"), "val": hltbStrip.fmtHours(root.game.hltbExtra), "col": "#58d68d" }] : []),
                        ...(root.game?.hltbComplete > 0 ? [{ "lbl": I18n.tr("Completionist"), "val": hltbStrip.fmtHours(root.game.hltbComplete), "col": "#f16d6d" }] : [])
                    ]

                    Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        width: pillInner.implicitWidth
                        radius: 6
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                        Row {
                            id: pillInner
                            height: parent.height
                            spacing: 0

                            Rectangle {
                                height: parent.height
                                width: lblTxt.implicitWidth + 18
                                topLeftRadius: 6
                                bottomLeftRadius: 6
                                topRightRadius: 0
                                bottomRightRadius: 0
                                color: Theme.withAlpha(Theme.surfaceContainer, Math.max(0.55, ((SettingsData.fsUiTransparency ?? 65) / 100) * 0.92))
                                StyledText {
                                    id: lblTxt
                                    anchors.centerIn: parent
                                    text: modelData.lbl
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                }
                            }

                            Rectangle {
                                height: parent.height
                                width: valTxt.implicitWidth + 18
                                topLeftRadius: 0
                                bottomLeftRadius: 0
                                topRightRadius: 6
                                bottomRightRadius: 6
                                color: Theme.withAlpha(Theme.surfaceContainerHighest, Math.min(0.95, ((SettingsData.fsUiTransparency ?? 65) / 100) + 0.22))
                                StyledText {
                                    id: valTxt
                                    anchors.centerIn: parent
                                    text: modelData.val
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Bold
                                    color: modelData.col
                                }
                            }
                        }
                    }
                }
            }

            // Bottom-right storefront logo (same image badge as CarouselView)
            Item {
                id: stBadgeBox
                readonly property string src: solarisView.libraryBadgeUrl(root.game)
                visible: src !== ""
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: stBadgeImg.implicitWidth > 0 ? Math.min(180, Math.round(stBadgeImg.implicitWidth * (28 / stBadgeImg.implicitHeight))) : 110
                height: 28

                Image {
                    id: stBadgeImg
                    anchors.fill: parent
                    source: stBadgeBox.src
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: stBadgeImg
                    source: stBadgeImg
                    colorization: 1.0
                    colorizationColor: "#ffffff"
                }
            }
        }
    }

    readonly property bool moreMenuOpen: false
    property int moreCursor: 0
    readonly property var moreMenuItems: {
        const g = root.game;
        if (!g) return [];
        const list = [];
        if (!g.gone) {
            list.push({
                "icon": "tv_options_input_settings",
                "text": I18n.tr("Edit environment"),
                "danger": false,
                "enabled": true,
                "run": () => root.envEditRequested()
            });
        }
        list.push({
            "icon": "refresh",
            "text": I18n.tr("Refresh metadata"),
            "danger": false,
            "enabled": true,
            "run": () => Games.refreshMetadata(g)
        });
        list.push({
            "icon": "edit",
            "text": I18n.tr("Edit metadata"),
            "danger": false,
            "enabled": true,
            "run": () => root.editRequested()
        });
        if (g.logs) {
            list.push({
                "icon": "description",
                "text": I18n.tr("Open logs"),
                "danger": false,
                "enabled": true,
                "run": () => Qt.openUrlExternally(Paths.fileUrl(g.logs))
            });
        }
        list.push({
            "icon": g.hidden ? "visibility" : "visibility_off",
            "text": g.hidden ? I18n.tr("Unhide") : I18n.tr("Hide"),
            "danger": false,
            "enabled": true,
            "run": () => Games.setHidden(g, !g.hidden)
        });
        if (g.launcher && !g.gone) {
            list.push({
                "icon": "delete_forever",
                "text": I18n.tr("Uninstall"),
                "danger": true,
                "enabled": !root.running,
                "run": () => Games.uninstall(g)
            });
        }
        if (!g.launcher) {
            list.push({
                "icon": "delete",
                "text": I18n.tr("Remove"),
                "danger": true,
                "enabled": !root.running,
                "run": () => root.removeRequested()
            });
        }
        return list;
    }

    function handleMoreMenu(action) {
        const items = moreMenuItems;
        if (!items || items.length === 0) return;
        switch (action) {
        case "up":
            for (let i = 0; i < items.length; i++) {
                moreCursor = (moreCursor - 1 + items.length) % items.length;
                if (items[moreCursor].enabled) break;
            }
            SoundService.playNav();
            return;
        case "down":
            for (let i = 0; i < items.length; i++) {
                moreCursor = (moreCursor + 1) % items.length;
                if (items[moreCursor].enabled) break;
            }
            SoundService.playNav();
            return;
        case "accept": {
            const it = items[moreCursor];
            if (it && it.enabled) {
                solarisMore._hoverLatched = false;
                SoundService.playActivate();
                if (it.run) it.run();
            }
            return;
        }
        }
    }

    Rectangle {
        id: back

        property bool _backHoverLatched: false
        readonly property bool expanded: _backHoverLatched || activeFocus

        Timer {
            id: backHoverTimer
            interval: 220
            repeat: false
            onTriggered: if (!backMouse.containsMouse) back._backHoverLatched = false
        }
        Connections {
            target: backMouse
            function onContainsMouseChanged() {
                if (backMouse.containsMouse) {
                    backHoverTimer.stop();
                    back._backHoverLatched = true;
                } else {
                    backHoverTimer.restart();
                }
            }
        }
        opacity: root.textArrival
        activeFocusOnTab: true
        x: Theme.spacingL
        y: Math.max(root.topInset, Theme.spacingL)
        height: Theme.iconButtonSize
        width: expanded ? (backRow.implicitWidth + Theme.spacingL * 1.4) : height
        radius: height / 2
        clip: true
        color: expanded ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.85) : Theme.withAlpha(Theme.hostSurface, 0.6)
        border.width: activeFocus ? Theme.currentRingWidth : 1
        border.color: activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.35)

        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

        KeyNavigation.down: SettingsData.solarisDetailPanel ? (achBox.t > 0 ? achBox : solarisPlay) : play
        Keys.onReturnPressed: event => { root.backRequested(); event.accepted = true; }
        Keys.onSpacePressed: event => { root.backRequested(); event.accepted = true; }

        Row {
            id: backRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: (back.height - Theme.iconSize) / 2
            spacing: Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "arrow_back"
                size: Theme.iconSize
                color: back.expanded ? Theme.primary : Theme.surfaceText
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Back")
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.surfaceText
                opacity: back.expanded ? 1 : 0
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
            }
        }

        MouseArea {
            id: backMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.backRequested()
        }
    }

    readonly property bool descExpanded: descCard.expanded
    property rect descOrigin: Qt.rect(0, 0, 0, 0)
    property rect langOrigin: Qt.rect(0, 0, 0, 0)
    property rect achOrigin: Qt.rect(0, 0, 0, 0)

    function captureOrigin(item) {
        if (!item) return Qt.rect(root.width * 0.4, root.height * 0.4, root.width * 0.2, root.height * 0.2);
        const p = item.mapToItem(root, 0, 0);
        return Qt.rect(p.x, p.y, item.width, item.height);
    }

    function openDescModal(src) {
        descOrigin = captureOrigin(src || solarisDesc);
        descCard.expanded = true;
    }

    function closeDescModal() {
        descCard.expanded = false;
        Qt.callLater(() => {
            if (root.game?.description)
                solarisDesc.forceActiveFocus();
            else
                solarisPlay.forceActiveFocus();
        });
    }

    // Hero-morphing full description reader (expands directly from solarisDesc with DDialog's exact backdrop!)
    Item {
        id: fullDescOverlay
        property real openProgress: descCard.expanded ? 1 : 0
        Behavior on openProgress {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Style.expressiveDurations.expressiveDefaultSpatial
                easing.bezierCurve: Style.expressiveCurves.expressiveDefaultSpatial
            }
        }
        anchors.fill: parent
        z: 90
        visible: openProgress > 0.01
        focus: descCard.expanded

        Rectangle {
            anchors.fill: parent
            color: Style.backdropColor
            opacity: descCard.expanded ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Style.expressiveDurations.expressiveEffects
                    easing.bezierCurve: Style.expressiveCurves.expressiveEffects
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: descCard.expanded
                onClicked: root.closeDescModal()
            }
        }

        Keys.onEscapePressed: event => { root.closeDescModal(); event.accepted = true; }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_B || event.key === Qt.Key_Backspace) {
                root.closeDescModal();
                event.accepted = true;
            }
        }

        Rectangle {
            readonly property real t: fullDescOverlay.openProgress
            readonly property rect from: root.descOrigin
            readonly property real targetW: Math.round(fullDescOverlay.width * 0.60)
            readonly property real targetH: Math.min(Math.round(fullDescOverlay.height * 0.62), fullDescCol.implicitHeight + Theme.spacingXL * 2)
            readonly property real targetX: (fullDescOverlay.width - targetW) / 2
            readonly property real targetY: (fullDescOverlay.height - targetH) / 2
            x: from.x + (targetX - from.x) * t
            y: from.y + (targetY - from.y) * t
            width: from.width + (targetW - from.width) * t
            height: from.height + (targetH - from.height) * t
            radius: 6 + ((SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) - 6) * t
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.76, (SettingsData.fsUiTransparency ?? 66) / 100))
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
            clip: true

            MouseArea { anchors.fill: parent }

            DFlickable {
                anchors.fill: parent
                anchors.margins: Theme.spacingXL
                contentHeight: fullDescCol.implicitHeight
                opacity: Math.max(0, (fullDescOverlay.openProgress - 0.2) / 0.8)
                clip: true

                Column {
                    id: fullDescCol
                    width: parent.width
                    spacing: Theme.spacingM

                    StyledText {
                        text: root.game?.name ?? ""
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.primary
                    }

                    StyledText {
                        width: parent.width
                        text: root.game?.description ?? ""
                        font.pixelSize: Theme.fontSizeMedium + 2
                        color: Theme.surfaceText
                        wrapMode: Text.WordWrap
                        lineHeight: 1.4
                    }
                }
            }
        }
    }

    // CheckLocalizations-style popup state (scrollable via keyboard & controller)
    property bool langMenuOpen: false
    property bool langLoading: false
    property var langItems: []
    property int langCursor: 0

    function openLangMenu() {
        if (!root.game?.id || (root.game?.languages?.length ?? 0) === 0)
            return;
        langOrigin = captureOrigin(solarisLangRow);
        langCursor = 0;
        langItems = [];
        langLoading = true;
        langMenuOpen = true;
        Qt.callLater(() => langMenuOverlay.forceActiveFocus());
        const gid = root.game.id;
        Backend.call("games.localizations", { "id": gid }, res => {
            if (root.game?.id !== gid) return;
            langLoading = false;
            if (!res || res.error) return;
            langItems = res.items || [];
        });
    }

    function closeLangMenu() {
        langMenuOpen = false;
        Qt.callLater(() => {
            if (solarisLangRow.hasLangs) solarisLangRow.forceActiveFocus();
            else solarisPlay.forceActiveFocus();
        });
    }

    function ensureLangVisible() {
        const rowH = 40 + (Theme.groupedListGap ?? 3);
        const top = langCursor * rowH;
        const bottom = top + rowH;
        if (top < langFlick.contentY)
            langFlick.contentY = Math.max(0, top);
        else if (bottom > langFlick.contentY + langFlick.height)
            langFlick.contentY = Math.max(0, bottom - langFlick.height + Theme.spacingS);
    }

    function handleLangMenu(action) {
        const n = langItems.length;
        switch (action) {
        case "up":
            if (n > 0) {
                langCursor = (langCursor - 1 + n) % n;
                ensureLangVisible();
                SoundService.playNav();
            }
            return;
        case "down":
            if (n > 0) {
                langCursor = (langCursor + 1) % n;
                ensureLangVisible();
                SoundService.playNav();
            }
            return;
        case "back":
        case "accept":
            closeLangMenu();
            return;
        }
    }

    FocusScope {
        id: langMenuOverlay
        property real openProgress: root.langMenuOpen ? 1 : 0
        Behavior on openProgress {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Style.expressiveDurations.expressiveDefaultSpatial
                easing.bezierCurve: Style.expressiveCurves.expressiveDefaultSpatial
            }
        }
        anchors.fill: parent
        visible: openProgress > 0.01
        z: 194
        focus: root.langMenuOpen
        Keys.onUpPressed: event => { root.handleLangMenu("up"); event.accepted = true; }
        Keys.onDownPressed: event => { root.handleLangMenu("down"); event.accepted = true; }
        Keys.onEscapePressed: event => { root.handleLangMenu("back"); event.accepted = true; }
        Keys.onReturnPressed: event => { root.handleLangMenu("back"); event.accepted = true; }

        Rectangle {
            id: langBackdrop
            anchors.fill: parent
            color: Style.backdropColor
            opacity: root.langMenuOpen ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Style.expressiveDurations.expressiveEffects
                    easing.bezierCurve: Style.expressiveCurves.expressiveEffects
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.langMenuOpen
                onClicked: root.closeLangMenu()
            }
        }

        Rectangle {
            readonly property real t: langMenuOverlay.openProgress
            readonly property rect from: root.langOrigin
            readonly property real targetW: Math.min(Math.round(langMenuOverlay.width * 0.48), 540)
            readonly property real targetH: Math.min(Math.round(langMenuOverlay.height * 0.68), Math.max(200, langCol.implicitHeight + Theme.spacingL * 2))
            readonly property real targetX: (langMenuOverlay.width - targetW) / 2
            readonly property real targetY: (langMenuOverlay.height - targetH) / 2
            x: from.x + (targetX - from.x) * t
            y: from.y + (targetY - from.y) * t
            width: from.width + (targetW - from.width) * t
            height: from.height + (targetH - from.height) * t
            clip: true
            radius: 7 + ((SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) - 7) * t
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.76, (SettingsData.fsUiTransparency ?? 66) / 100))
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

            MouseArea { anchors.fill: parent }

            Column {
                id: langCol
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingS
                opacity: Math.max(0, (langMenuOverlay.openProgress - 0.2) / 0.8)

                Row {
                    id: langHeaderRow
                    width: parent.width
                    spacing: Theme.spacingS
                    DIcon {
                        name: "translate"
                        size: 20
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("Localizations — %1").arg(root.game?.name ?? "")
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                        width: parent.width - 36
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Table header matching CheckLocalizations reference: Language | UI | Audio | Subtitles
                Row {
                    width: parent.width
                    height: 26
                    StyledText {
                        width: parent.width - 216
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Language")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                        color: Theme.surfaceVariantText
                    }
                    StyledText { width: 72; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("UI"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: Theme.surfaceVariantText }
                    StyledText { width: 72; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Audio"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: Theme.surfaceVariantText }
                    StyledText { width: 72; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: I18n.tr("Subtitles"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: Theme.surfaceVariantText }
                }

                StyledText {
                    visible: root.langLoading
                    text: I18n.tr("Loading localization details…")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                DFlickable {
                    id: langFlick
                    visible: !root.langLoading && root.langItems.length > 0
                    width: parent.width
                    height: Math.min(Math.round(langMenuOverlay.height * 0.50), langListCol.implicitHeight)
                    contentHeight: langListCol.implicitHeight
                    clip: true

                    Column {
                        id: langListCol
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 3

                        Repeater {
                            model: root.langItems
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool focusedRow: root.langMenuOpen && root.langCursor === index
                                readonly property bool first: index === 0
                                readonly property bool last: index === root.langItems.length - 1
                                readonly property real outerR: SettingsData.fsCornerRadius ? Math.min(16, SettingsData.fsCornerRadius) : 14
                                readonly property real innerR: Theme.groupedListInnerRadius ?? 6
                                width: langListCol.width
                                height: 40
                                topLeftRadius: first || focusedRow ? outerR : innerR
                                topRightRadius: first || focusedRow ? outerR : innerR
                                bottomLeftRadius: last || focusedRow ? outerR : innerR
                                bottomRightRadius: last || focusedRow ? outerR : innerR
                                color: focusedRow ? Theme.withAlpha(Theme.primary, 0.26) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.88)
                                border.width: focusedRow ? Math.max(2, Theme.currentRingWidth) : 1
                                border.color: focusedRow ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.58)

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.spacingM
                                    anchors.rightMargin: Theme.spacingS
                                        Row {
                                            width: parent.width - 216
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.spacingS
                                            Rectangle {
                                                id: langFlagChip
                                                readonly property string flagUrl: solarisView.langFlagUrl(modelData.language)
                                                width: 24
                                                height: 16
                                                radius: 3
                                                clip: true
                                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                                                anchors.verticalCenter: parent.verticalCenter
                                                Image {
                                                    anchors.fill: parent
                                                    source: langFlagChip.flagUrl
                                                    visible: langFlagChip.flagUrl !== ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    smooth: true
                                                }
                                                StyledText {
                                                    anchors.centerIn: parent
                                                    visible: langFlagChip.flagUrl === ""
                                                    text: solarisView.langFlag(modelData.language)
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                    color: Theme.surfaceText
                                                }
                                            }
                                            StyledText {
                                                text: modelData.language
                                                font.pixelSize: Theme.fontSizeSmall + 1
                                                color: Theme.surfaceText
                                                elide: Text.ElideRight
                                                width: parent.width - 34
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }
                                    Item { width: 72; height: parent.height; DIcon { anchors.centerIn: parent; size: 20; name: modelData.ui ? "check_circle" : "cancel"; color: modelData.ui ? "#34c759" : "#e5484d" } }
                                    Item { width: 72; height: parent.height; DIcon { anchors.centerIn: parent; size: 20; name: modelData.audio === undefined || modelData.audio === null ? "remove_circle_outline" : (modelData.audio ? "check_circle" : "cancel"); color: modelData.audio === undefined || modelData.audio === null ? Theme.surfaceVariantText : (modelData.audio ? "#34c759" : "#e5484d") } }
                                    Item { width: 72; height: parent.height; DIcon { anchors.centerIn: parent; size: 20; name: modelData.subtitles ? "check_circle" : "cancel"; color: modelData.subtitles ? "#34c759" : "#e5484d" } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: root.langCursor = index
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Achievements popup state — split into Achieved & Pending tabs (L/R switch tabs, U/D scroll)
    property bool achMenuOpen: false
    property bool achLoading: false
    property var achItems: []
    property var achUnlocked: []
    property var achLocked: []
    property int achTab: 0 // 0 = Achieved, 1 = Pending
    property int achCursor: 0
    readonly property var achActiveList: achTab === 0 ? achUnlocked : achLocked

    function openAchMenu() {
        if (!root.game?.id || (root.game?.achievementsTotal ?? 0) <= 0)
            return;
        achOrigin = captureOrigin(achBox);
        achCursor = 0;
        achTab = 0;
        achItems = [];
        achUnlocked = [];
        achLocked = [];
        achLoading = true;
        achMenuOpen = true;
        Qt.callLater(() => achMenuOverlay.forceActiveFocus());
        const gid = root.game.id;
        Backend.call("games.achievements", { "id": gid }, res => {
            if (root.game?.id !== gid) return;
            achLoading = false;
            if (!res || res.error) return;
            achItems = res.items || [];
            achUnlocked = res.unlocked || [];
            achLocked = res.locked || [];
            achTab = achUnlocked.length > 0 ? 0 : 1;
        });
    }

    function closeAchMenu() {
        achMenuOpen = false;
        Qt.callLater(() => {
            if (achBox.t > 0) achBox.forceActiveFocus();
            else solarisPlay.forceActiveFocus();
        });
    }

    function ensureAchVisible() {
        const rowH = 58 + (Theme.groupedListGap ?? 3);
        const top = achCursor * rowH;
        const bottom = top + rowH;
        if (top < achFlick.contentY)
            achFlick.contentY = Math.max(0, top);
        else if (bottom > achFlick.contentY + achFlick.height)
            achFlick.contentY = Math.max(0, bottom - achFlick.height + Theme.spacingS);
    }

    function handleAchMenu(action) {
        const n = achActiveList.length;
        switch (action) {
        case "left":
        case "previous":
            if (achTab !== 0) {
                achTab = 0;
                achCursor = 0;
                achFlick.contentY = 0;
                achTabAnim.restart();
                SoundService.playNav();
            }
            return;
        case "right":
        case "next":
            if (achTab !== 1) {
                achTab = 1;
                achCursor = 0;
                achFlick.contentY = 0;
                achTabAnim.restart();
                SoundService.playNav();
            }
            return;
        case "up":
            if (n > 0) {
                achCursor = (achCursor - 1 + n) % n;
                ensureAchVisible();
                SoundService.playNav();
            }
            return;
        case "down":
            if (n > 0) {
                achCursor = (achCursor + 1) % n;
                ensureAchVisible();
                SoundService.playNav();
            }
            return;
        case "back":
        case "accept":
            closeAchMenu();
            return;
        }
    }

    FocusScope {
        id: achMenuOverlay
        property real openProgress: root.achMenuOpen ? 1 : 0
        Behavior on openProgress {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Style.expressiveDurations.expressiveDefaultSpatial
                easing.bezierCurve: Style.expressiveCurves.expressiveDefaultSpatial
            }
        }
        anchors.fill: parent
        visible: openProgress > 0.01
        z: 192
        focus: root.achMenuOpen
        Keys.onUpPressed: event => { root.handleAchMenu("up"); event.accepted = true; }
        Keys.onDownPressed: event => { root.handleAchMenu("down"); event.accepted = true; }
        Keys.onLeftPressed: event => { root.handleAchMenu("left"); event.accepted = true; }
        Keys.onRightPressed: event => { root.handleAchMenu("right"); event.accepted = true; }
        Keys.onEscapePressed: event => { root.handleAchMenu("back"); event.accepted = true; }
        Keys.onReturnPressed: event => { root.handleAchMenu("back"); event.accepted = true; }

        Rectangle {
            id: achBackdrop
            anchors.fill: parent
            color: Style.backdropColor
            opacity: root.achMenuOpen ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Style.expressiveDurations.expressiveEffects
                    easing.bezierCurve: Style.expressiveCurves.expressiveEffects
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.achMenuOpen
                onClicked: root.closeAchMenu()
            }
        }

        Rectangle {
            readonly property real t: achMenuOverlay.openProgress
            readonly property rect from: root.achOrigin
            readonly property real targetW: Math.min(Math.round(achMenuOverlay.width * 0.52), 620)
            readonly property real targetH: Math.min(Math.round(achMenuOverlay.height * 0.72), 540)
            readonly property real targetX: (achMenuOverlay.width - targetW) / 2
            readonly property real targetY: (achMenuOverlay.height - targetH) / 2
            x: from.x + (targetX - from.x) * t
            y: from.y + (targetY - from.y) * t
            width: from.width + (targetW - from.width) * t
            height: from.height + (targetH - from.height) * t
            clip: true
            radius: 10 + ((SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) - 10) * t
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.76, (SettingsData.fsUiTransparency ?? 66) / 100))
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

            MouseArea { anchors.fill: parent }

            Column {
                id: achCol
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingS
                opacity: Math.max(0, (achMenuOverlay.openProgress - 0.2) / 0.8)

                Row {
                    id: achHeaderRow
                    width: parent.width
                    spacing: Theme.spacingS
                    DIcon {
                        name: "emoji_events"
                        size: 22
                        color: "#f5c451"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("Achievements — %1").arg(root.game?.name ?? "")
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                        width: parent.width - 36
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Achieved / Pending tabs with direct per-button binds (LB / ← = Achieved, RB / → = Pending)
                Row {
                    id: achTabBar
                    visible: !root.achLoading && (root.achUnlocked.length > 0 || root.achLocked.length > 0)
                    width: parent.width
                    height: 44
                    spacing: 4

                    Repeater {
                        model: [
                            { "idx": 0, "text": I18n.tr("Achieved (%1)").arg(root.achUnlocked.length), "icon": "emoji_events", "pad": "previous", "key": "←" },
                            { "idx": 1, "text": I18n.tr("Pending (%1)").arg(root.achLocked.length), "icon": "lock", "pad": "next", "key": "→" }
                        ]
                        Rectangle {
                            id: achSeg
                            required property var modelData
                            readonly property bool sel: root.achTab === modelData.idx
                            readonly property bool isFirst: modelData.idx === 0
                            readonly property real outerR: 22
                            readonly property real innerR: (sel || achSegMouse.containsMouse) ? 22 : 6
                            width: (achTabBar.width - achTabBar.spacing) / 2
                            height: achTabBar.height
                            topLeftRadius: isFirst ? outerR : innerR
                            bottomLeftRadius: isFirst ? outerR : innerR
                            topRightRadius: isFirst ? innerR : outerR
                            bottomRightRadius: isFirst ? innerR : outerR
                            color: sel ? (modelData.idx === 0 ? "#f5c451" : Theme.primary) : (achSegMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainerHighest)

                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 150 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                readonly property color fg: achSeg.sel ? (achSeg.modelData.idx === 0 ? "#111111" : Theme.primaryText) : Theme.surfaceText

                                // Hint BEFORE icon+label on Achieved tab (index 0)
                                PadButton {
                                    visible: achSeg.modelData.idx === 0 && Gamepad.hinting
                                    button: achSeg.modelData.pad
                                    size: 26
                                    tint: parent.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: achSeg.modelData.idx === 0 && !Gamepad.hinting
                                    height: 24
                                    width: Math.max(24, achKeyTxtL.implicitWidth + 10)
                                    radius: 6
                                    color: Theme.withAlpha(parent.fg, achSeg.sel ? 0.2 : 0.14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    StyledText {
                                        id: achKeyTxtL
                                        anchors.centerIn: parent
                                        text: achSeg.modelData.key
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: parent.parent.fg
                                    }
                                }

                                DIcon {
                                    name: achSeg.modelData.icon
                                    size: 16
                                    color: parent.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                StyledText {
                                    text: achSeg.modelData.text
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: achSeg.sel ? Font.Bold : Font.Medium
                                    color: parent.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                // Hint AFTER count on Pending tab (index 1)
                                PadButton {
                                    visible: achSeg.modelData.idx === 1 && Gamepad.hinting
                                    button: achSeg.modelData.pad
                                    size: 26
                                    tint: parent.fg
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: achSeg.modelData.idx === 1 && !Gamepad.hinting
                                    height: 24
                                    width: Math.max(24, achKeyTxtR.implicitWidth + 10)
                                    radius: 6
                                    color: Theme.withAlpha(parent.fg, achSeg.sel ? 0.2 : 0.14)
                                    anchors.verticalCenter: parent.verticalCenter
                                    StyledText {
                                        id: achKeyTxtR
                                        anchors.centerIn: parent
                                        text: achSeg.modelData.key
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: parent.parent.fg
                                    }
                                }
                            }

                            MouseArea {
                                id: achSegMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.achTab !== achSeg.modelData.idx) {
                                        root.achTab = achSeg.modelData.idx;
                                        root.achCursor = 0;
                                        achFlick.contentY = 0;
                                        achTabAnim.restart();
                                        SoundService.playNav();
                                    }
                                }
                            }
                        }
                    }
                }

                StyledText {
                    visible: root.achLoading
                    text: I18n.tr("Loading achievements…")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                StyledText {
                    visible: !root.achLoading && root.achUnlocked.length === 0 && root.achLocked.length === 0
                    text: I18n.tr("Detailed achievement list unavailable for this store.")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                StyledText {
                    visible: !root.achLoading && (root.achUnlocked.length > 0 || root.achLocked.length > 0) && root.achActiveList.length === 0
                    text: root.achTab === 0 ? I18n.tr("No achievements unlocked yet.") : I18n.tr("All achievements unlocked!")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                // Rounded container around the achievement list with exact bottom padding matching top/left/right
                Rectangle {
                    visible: !root.achLoading && root.achActiveList.length > 0
                    width: parent.width
                    height: Math.max(0, achCol.height - achHeaderRow.height - achCol.spacing - (achTabBar.visible ? achTabBar.height + achCol.spacing : 0))
                    radius: SettingsData.fsCornerRadius ? Math.min(18, SettingsData.fsCornerRadius) : 16
                    color: Theme.withAlpha(Theme.surfaceContainerLow, 0.72)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
                    clip: true

                    DFlickable {
                        id: achFlick
                        anchors.fill: parent
                        anchors.margins: Theme.spacingS
                        contentHeight: achListCol.implicitHeight
                        clip: true
                        transform: Translate { id: achListShift; y: 0 }

                        ParallelAnimation {
                            id: achTabAnim
                            NumberAnimation { target: achFlick; property: "opacity"; from: 0.25; to: 1; duration: 180; easing.type: Easing.OutCubic }
                            NumberAnimation { target: achListShift; property: "y"; from: 10; to: 0; duration: 200; easing.type: Easing.OutCubic }
                        }

                        Column {
                            id: achListCol
                            width: parent.width
                            spacing: Theme.groupedListGap ?? 4

                            Repeater {
                                model: root.achActiveList
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property bool isAch: root.achTab === 0
                                    readonly property bool focusedRow: root.achMenuOpen && root.achCursor === index
                                    readonly property bool first: index === 0
                                    readonly property bool last: index === root.achActiveList.length - 1
                                    readonly property real outerR: SettingsData.fsCornerRadius ? Math.min(14, SettingsData.fsCornerRadius) : 12
                                    readonly property real innerR: Theme.groupedListInnerRadius ?? 4
                                    width: achListCol.width
                                    height: 58
                                    opacity: isAch ? 1 : (focusedRow ? 0.94 : 0.72)
                                    topLeftRadius: first || focusedRow ? outerR : innerR
                                    topRightRadius: first || focusedRow ? outerR : innerR
                                    bottomLeftRadius: last || focusedRow ? outerR : innerR
                                    bottomRightRadius: last || focusedRow ? outerR : innerR
                                    color: focusedRow
                                        ? Theme.withAlpha(isAch ? "#f5c451" : Theme.primary, 0.26)
                                        : Theme.withAlpha(isAch ? Theme.surfaceContainerHighest : Theme.surfaceContainer, isAch ? 0.90 : 0.85)
                                    border.width: focusedRow ? Math.max(2, Theme.currentRingWidth) : 1
                                    border.color: focusedRow ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, isAch ? 0.58 : 0.48)

                                    Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                                    Row {
                                        anchors.fill: parent
                                        anchors.margins: Theme.spacingS
                                        anchors.leftMargin: Theme.spacingM
                                        anchors.rightMargin: Theme.spacingM
                                        spacing: Theme.spacingM

                                        Image {
                                            width: 38
                                            height: 38
                                            anchors.verticalCenter: parent.verticalCenter
                                            source: modelData.icon || ""
                                            fillMode: Image.PreserveAspectFit
                                            visible: !!modelData.icon
                                        }

                                        Column {
                                            width: Math.max(80, parent.width - 54)
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2
                                            StyledText {
                                                width: parent.width
                                                text: modelData.name || modelData.id
                                                font.pixelSize: Theme.fontSizeSmall + 1
                                                font.weight: Font.DemiBold
                                                color: Theme.surfaceText
                                                elide: Text.ElideRight
                                            }
                                            StyledText {
                                                width: parent.width
                                                visible: !!modelData.description
                                                text: modelData.description || ""
                                                font.pixelSize: Theme.fontSizeSmall - 1
                                                color: Theme.surfaceVariantText
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onEntered: root.achCursor = index
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Media Viewer state (trailers + screenshots, hero-morphing expanded modal matching Achievements)
    property var mediaItems: []
    property int mediaIndex: 0
    property bool mediaMenuOpen: false
    property string _mediaFetchedForId: ""
    property rect mediaOrigin: Qt.rect(0, 0, 0, 0)

    Shortcut {
        sequence: "["
        enabled: solarisView.visible && !root.mediaMenuOpen && !root.achMenuOpen && !root.langMenuOpen && !root.dlcMenuOpen && !root.descExpanded
        onActivated: root.stepMedia(-1)
    }
    Shortcut {
        sequence: "]"
        enabled: solarisView.visible && !root.mediaMenuOpen && !root.achMenuOpen && !root.langMenuOpen && !root.dlcMenuOpen && !root.descExpanded
        onActivated: root.stepMedia(1)
    }
    Shortcut {
        sequence: "E"
        enabled: solarisView.visible && !root.mediaMenuOpen && !root.achMenuOpen && !root.langMenuOpen && !root.dlcMenuOpen && !root.descExpanded
        onActivated: root.openMediaMenu()
    }

    function stepMedia(delta) {
        const n = mediaItems.length;
        if (n <= 1) return;
        mediaIndex = (mediaIndex + delta + n) % n;
        SoundService.playNav();
        if (Theme.animationsEnabled) {
            mediaCardFadeAnim.restart();
            mediaCardScaleAnim.restart();
            if (mediaMenuOpen)
                mediaModalFadeAnim.restart();
        }
        syncTrailerPlayback();
    }

    function syncTrailerPlayback() {
        const it = mediaItems[mediaIndex];
        const isVid = !!(it && it.type === "video" && it.url);
        // Expanded modal player (with audio setting)
        if (mediaMenuOpen && isVid) {
            inlineMediaPlayer.stop();
            inlineMediaPlayer.source = "";
            if (String(mediaPlayer.source) !== String(it.url))
                mediaPlayer.source = it.url;
            Qt.callLater(() => {
                if (root.mediaMenuOpen && root.mediaItems[root.mediaIndex]?.url === it.url)
                    mediaPlayer.play();
            });
        } else {
            mediaPlayer.stop();
            mediaPlayer.source = "";
            // Inline muted preview on the detail card when a video is active
            if (solarisView.visible && !mediaMenuOpen && isVid) {
                if (String(inlineMediaPlayer.source) !== String(it.url))
                    inlineMediaPlayer.source = it.url;
                Qt.callLater(() => {
                    if (solarisView.visible && !root.mediaMenuOpen && root.mediaItems[root.mediaIndex]?.url === it.url)
                        inlineMediaPlayer.play();
                });
            } else {
                inlineMediaPlayer.stop();
                inlineMediaPlayer.source = "";
            }
        }
    }

    function fetchMedia() {
        const gid = root.game?.id ?? "";
        if (gid === _mediaFetchedForId && gid !== "")
            return;
        _mediaFetchedForId = gid;
        mediaIndex = 0;
        mediaMenuOpen = false;
        inlineMediaPlayer.stop();
        inlineMediaPlayer.source = "";
        mediaPlayer.stop();
        mediaPlayer.source = "";
        const hero = root.game?.art?.hero ?? "";
        mediaItems = hero ? [{ "type": "image", "title": "Artwork", "thumb": hero, "url": hero, "local": true }] : [];
        if (!gid) return;
        Backend.call("games.media", { "id": gid }, res => {
            if (root.game?.id !== gid) return;
            if (res && !res.error && res.items && res.items.length > 0) {
                mediaItems = res.items;
                syncTrailerPlayback();
            }
        });
    }

    function openMediaMenu() {
        if (mediaItems.length === 0) return;
        mediaOrigin = captureOrigin(solarisMediaCard);
        mediaMenuOpen = true;
        Qt.callLater(() => {
            mediaMenuOverlay.forceActiveFocus();
            syncTrailerPlayback();
        });
    }

    function closeMediaMenu() {
        mediaMenuOpen = false;
        mediaPlayer.stop();
        mediaPlayer.source = "";
        Qt.callLater(() => {
            solarisPlay.forceActiveFocus();
            syncTrailerPlayback();
        });
    }

    function handleMediaMenu(action) {
        switch (action) {
        case "left":
            stepMedia(-1);
            return;
        case "right":
            stepMedia(1);
            return;
        case "back":
            closeMediaMenu();
            return;
        case "accept": {
            const it = mediaItems[mediaIndex];
            if (it?.type === "video") {
                if (mediaPlayer.playbackState === MediaPlayer.PlayingState)
                    mediaPlayer.pause();
                else
                    mediaPlayer.play();
            } else {
                closeMediaMenu();
            }
            return;
        }
        }
    }

    FocusScope {
        id: mediaMenuOverlay
        property real openProgress: root.mediaMenuOpen ? 1 : 0
        Behavior on openProgress {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Style.expressiveDurations.expressiveDefaultSpatial
                easing.bezierCurve: Style.expressiveCurves.expressiveDefaultSpatial
            }
        }
        anchors.fill: parent
        visible: openProgress > 0.01
        z: 196
        focus: root.mediaMenuOpen
        Keys.onLeftPressed: event => { root.handleMediaMenu("left"); event.accepted = true; }
        Keys.onRightPressed: event => { root.handleMediaMenu("right"); event.accepted = true; }
        Keys.onReturnPressed: event => { root.handleMediaMenu("accept"); event.accepted = true; }
        Keys.onSpacePressed: event => { root.handleMediaMenu("accept"); event.accepted = true; }
        Keys.onEscapePressed: event => { root.handleMediaMenu("back"); event.accepted = true; }

        Rectangle {
            anchors.fill: parent
            color: Style.backdropColor
            opacity: root.mediaMenuOpen ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Style.expressiveDurations.expressiveEffects
                    easing.bezierCurve: Style.expressiveCurves.expressiveEffects
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.mediaMenuOpen
                onClicked: root.closeMediaMenu()
            }
        }

        Rectangle {
            readonly property real t: mediaMenuOverlay.openProgress
            readonly property rect from: root.mediaOrigin
            readonly property real targetW: Math.min(Math.round(mediaMenuOverlay.width * 0.80), 1280)
            readonly property real targetH: Math.min(Math.round(mediaMenuOverlay.height * 0.78), 760)
            readonly property real targetX: (mediaMenuOverlay.width - targetW) / 2
            readonly property real targetY: (mediaMenuOverlay.height - targetH) / 2
            readonly property var curItem: root.mediaItems[root.mediaIndex] ?? null
            x: from.x + (targetX - from.x) * t
            y: from.y + (targetY - from.y) * t
            width: from.width + (targetW - from.width) * t
            height: from.height + (targetH - from.height) * t
            clip: true
            radius: (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL)
            color: Theme.withAlpha("#0c0c0f", 0.92)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)

            MouseArea { anchors.fill: parent }

            Image {
                id: mediaModalImg
                anchors.fill: parent
                visible: !!parent.curItem && (parent.curItem.type !== "video" || !mediaPlayer.hasVideo)
                source: parent.curItem ? (parent.curItem.local ? Paths.fileUrl(parent.curItem.url) : (parent.curItem.type === "video" ? (parent.curItem.thumb || "") : parent.curItem.url)) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                NumberAnimation { id: mediaModalFadeAnim; target: mediaModalImg; property: "opacity"; from: 0.2; to: 1; duration: 220; easing.type: Easing.OutCubic }
            }

            VideoOutput {
                id: mediaVideoOut
                anchors.fill: parent
                visible: parent.curItem?.type === "video" && mediaPlayer.hasVideo
            }

            MediaPlayer {
                id: mediaPlayer
                videoOutput: mediaVideoOut
                autoPlay: true
                loops: MediaPlayer.Infinite
                audioOutput: AudioOutput {
                    muted: !SettingsData.uiSoundsEnabled || !SettingsData.soundTrailers
                    volume: 0.75
                }
                onMediaStatusChanged: {
                    if (root.mediaMenuOpen && root.mediaItems[root.mediaIndex]?.type === "video" &&
                        (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)) {
                        play();
                    }
                }
            }

            DLoadingIndicator {
                anchors.centerIn: parent
                width: 42
                height: 42
                visible: root.mediaMenuOpen && parent.curItem?.type === "video" && !mediaPlayer.hasVideo &&
                         (mediaPlayer.mediaStatus === MediaPlayer.LoadingMedia || mediaPlayer.mediaStatus === MediaPlayer.BufferingMedia)
            }

            // Bottom overlay bar: title + counter + prev/next
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 44
                opacity: Math.max(0, (mediaMenuOverlay.openProgress - 0.3) / 0.7)
                color: Theme.withAlpha("#000000", 0.62)

                StyledText {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingL
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 180
                    text: parent.parent.curItem?.title || (root.game?.name ?? "")
                    font.pixelSize: Theme.fontSizeSmall + 1
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                    elide: Text.ElideRight
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS
                    visible: root.mediaItems.length > 1
                    DActionButton { iconName: "chevron_left"; buttonSize: 32; onClicked: root.stepMedia(-1) }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (root.mediaIndex + 1) + " / " + root.mediaItems.length
                        font.pixelSize: Theme.fontSizeSmall
                        color: "#ffffff"
                    }
                    DActionButton { iconName: "chevron_right"; buttonSize: 32; onClicked: root.stepMedia(1) }
                }
            }
        }
    }

    // DLC state (Playnite CheckDlc style: Owned selectable for install, Not Owned read-only)
    property string dlcGameId: ""
    property var dlcItems: []
    property var dlcOwned: []
    property var dlcUnowned: []
    property var selectedDlcs: []
    property bool dlcLoading: false
    property bool dlcMenuOpen: false
    property int dlcCursor: 0
    readonly property bool hasDlcStore: {
        const l = String(root.game?.launcher ?? "").toLowerCase();
        return l.startsWith("steam:") || l.startsWith("gog:") || l.startsWith("epic:");
    }
    readonly property bool hasDlcBtn: SettingsData.showDlc && root.hasDlcStore && !root.dlcLoading && root.dlcGameId === (root.game?.id ?? "") && root.dlcItems.length > 0

    function openDlcMenu() {
        if (!root.hasDlcBtn)
            return;
        dlcCursor = 0;
        dlcMenuOpen = true;
        Qt.callLater(() => dlcMenuOverlay.forceActiveFocus());
    }

    function closeDlcMenu() {
        dlcMenuOpen = false;
        Qt.callLater(() => {
            if (root.hasDlcBtn) solarisDlcBtn.forceActiveFocus();
            else solarisPlay.forceActiveFocus();
        });
    }

    function handleDlcMenu(action) {
        const n = dlcOwned.length;
        switch (action) {
        case "up":
            if (n > 0) {
                dlcCursor = (dlcCursor - 1 + n) % n;
                ensureDlcVisible();
                SoundService.playNav();
            }
            return;
        case "down":
            if (n > 0) {
                dlcCursor = (dlcCursor + 1) % n;
                ensureDlcVisible();
                SoundService.playNav();
            }
            return;
        case "accept":
            if (n > 0 && dlcOwned[dlcCursor]) {
                toggleDlc(dlcOwned[dlcCursor].id);
                SoundService.playActivate();
            } else {
                closeDlcMenu();
            }
            return;
        case "back":
            closeDlcMenu();
            return;
        }
    }

    function ensureDlcVisible() {
        const rowH = 42 + (Theme.groupedListGap ?? 3);
        const top = 28 + dlcCursor * rowH;
        const bottom = top + rowH;
        if (top < dlcFlick.contentY)
            dlcFlick.contentY = Math.max(0, top - 28);
        else if (bottom > dlcFlick.contentY + dlcFlick.height)
            dlcFlick.contentY = Math.max(0, bottom - dlcFlick.height + Theme.spacingS);
    }

    function toggleDlc(dlcId) {
        const cur = selectedDlcs.slice();
        const idx = cur.indexOf(dlcId);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.push(dlcId);
        selectedDlcs = cur;
    }

    property string _dlcFetchedForId: ""

    function fetchDlcs() {
        const gid = root.game?.id ?? "";
        // Avoid resetting/fluctuating the DLC button when background metadata updates emit onGameChanged for the same game!
        if (gid === _dlcFetchedForId && gid !== "")
            return;
        _dlcFetchedForId = gid;
        dlcGameId = "";
        selectedDlcs = [];
        dlcItems = [];
        dlcOwned = [];
        dlcUnowned = [];
        dlcMenuOpen = false;
        dlcCursor = 0;
        if (!SettingsData.showDlc || !gid || !root.hasDlcStore) {
            dlcLoading = false;
            return;
        }
        dlcLoading = true;
        Backend.call("games.dlcs", { "id": gid }, res => {
            if (root.game?.id !== gid) return;
            dlcLoading = false;
            if (!res || res.error) return;
            dlcItems = res.items || [];
            dlcOwned = res.owned || [];
            dlcUnowned = res.unowned || [];
            dlcGameId = gid;
        });
    }

    // Sort-popup-style DLC Picker overlay (DDialog expressive modal animation, translucent, controller/keyboard navigable)
    FocusScope {
        id: dlcMenuOverlay
        anchors.fill: parent
        visible: dlcBackdrop.opacity > 0.01
        z: 190
        focus: root.dlcMenuOpen
        Keys.onUpPressed: event => { root.handleDlcMenu("up"); event.accepted = true; }
        Keys.onDownPressed: event => { root.handleDlcMenu("down"); event.accepted = true; }
        Keys.onReturnPressed: event => { root.handleDlcMenu("accept"); event.accepted = true; }
        Keys.onSpacePressed: event => { root.handleDlcMenu("accept"); event.accepted = true; }
        Keys.onEscapePressed: event => { root.handleDlcMenu("back"); event.accepted = true; }

        Rectangle {
            id: dlcBackdrop
            anchors.fill: parent
            color: Style.backdropColor
            opacity: root.dlcMenuOpen ? ((SettingsData.popupBackdropDim ?? 30) / 100) : 0
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Style.expressiveDurations.expressiveEffects
                    easing.bezierCurve: Style.expressiveCurves.expressiveEffects
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.dlcMenuOpen
                onClicked: root.closeDlcMenu()
            }
        }

        Rectangle {
            property real entryScale: root.dlcMenuOpen ? 1 : 0.88
            anchors.centerIn: parent
            opacity: root.dlcMenuOpen ? 1 : 0
            scale: Math.min(1, entryScale)
            width: Math.min(Math.round(parent.width * 0.44), 520)
            Behavior on entryScale {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Theme.expressiveDurations?.expressiveDefaultSpatial ?? 300
                    easing.bezierCurve: Theme.expressiveCurves?.expressiveDefaultSpatial ?? [0.2, 0, 0, 1, 1, 1]
                }
            }
            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: Theme.expressiveDurations?.expressiveEffects ?? 200
                    easing.bezierCurve: Theme.expressiveCurves?.expressiveEffects ?? [0.2, 0, 0, 1, 1, 1]
                }
            }
            height: Math.min(Math.round(parent.height * 0.68), dlcCol.implicitHeight + Theme.spacingL * 2)
            radius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.75, (SettingsData.fsUiTransparency ?? 66) / 100))
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

            MouseArea { anchors.fill: parent }

            Column {
                id: dlcCol
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingS

                Row {
                    id: dlcHeaderRow
                    width: parent.width
                    spacing: Theme.spacingS
                    DIcon {
                        name: "extension"
                        size: 20
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("DLC — %1").arg(root.game?.name ?? "")
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                        width: parent.width - 36
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    visible: root.selectedDlcs.length > 0
                    text: I18n.tr("%1 selected — click Install to install base game + selected DLC").arg(root.selectedDlcs.length)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primary
                }

                DFlickable {
                    id: dlcFlick
                    width: parent.width
                    height: Math.min(Math.round(dlcMenuOverlay.height * 0.50), dlcListCol.implicitHeight)
                    contentHeight: dlcListCol.implicitHeight
                    clip: true

                    Column {
                        id: dlcListCol
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 3

                        // Owned DLC group
                        StyledText {
                            visible: root.dlcOwned.length > 0
                            text: I18n.tr("Owned (%1)").arg(root.dlcOwned.length)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.primary
                            topPadding: Theme.spacingXS
                            bottomPadding: Theme.spacingXS
                        }
                        Repeater {
                            model: root.dlcOwned
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool picked: root.selectedDlcs.indexOf(modelData.id) >= 0
                                readonly property bool focusedRow: root.dlcMenuOpen && root.dlcCursor === index
                                readonly property bool first: index === 0
                                readonly property bool last: index === root.dlcOwned.length - 1
                                readonly property real outerR: SettingsData.fsCornerRadius ? Math.min(16, SettingsData.fsCornerRadius) : 14
                                readonly property real innerR: Theme.groupedListInnerRadius ?? 6
                                width: dlcListCol.width
                                height: 42
                                topLeftRadius: first || focusedRow ? outerR : innerR
                                topRightRadius: first || focusedRow ? outerR : innerR
                                bottomLeftRadius: last || focusedRow ? outerR : innerR
                                bottomRightRadius: last || focusedRow ? outerR : innerR
                                color: focusedRow ? Theme.withAlpha(Theme.primary, 0.28) : (picked ? Theme.withAlpha(Theme.primary, 0.20) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.90))
                                border.width: focusedRow ? Math.max(2, Theme.currentRingWidth) : 1
                                border.color: focusedRow ? Theme.focusRingColor : (picked ? Theme.withAlpha(Theme.primary, 0.72) : Theme.withAlpha(Theme.outlineVariant, 0.58))

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.spacingM
                                    anchors.rightMargin: Theme.spacingM
                                    spacing: Theme.spacingS
                                    DIcon {
                                        name: picked ? "check_box" : "check_box_outline_blank"
                                        size: 20
                                        color: picked ? Theme.primary : Theme.surfaceVariantText
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: modelData.name || modelData.id
                                        font.pixelSize: Theme.fontSizeSmall + 1
                                        color: Theme.surfaceText
                                        elide: Text.ElideRight
                                        width: parent.width - 100
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: I18n.tr("Owned")
                                        font.pixelSize: Theme.fontSizeSmall
                                        color: Theme.primary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.dlcCursor = index
                                    onClicked: {
                                        root.dlcCursor = index;
                                        root.toggleDlc(modelData.id);
                                        SoundService.playNav();
                                    }
                                }
                            }
                        }

                        // Not Owned DLC group (view-only, cannot be selected to install)
                        StyledText {
                            visible: root.dlcUnowned.length > 0
                            text: I18n.tr("Not Owned (%1)").arg(root.dlcUnowned.length)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.surfaceVariantText
                            topPadding: Theme.spacingM
                            bottomPadding: Theme.spacingXS
                        }
                        Repeater {
                            model: root.dlcUnowned
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool first: index === 0
                                readonly property bool last: index === root.dlcUnowned.length - 1
                                readonly property real outerR: SettingsData.fsCornerRadius ? Math.min(16, SettingsData.fsCornerRadius) : 14
                                readonly property real innerR: Theme.groupedListInnerRadius ?? 6
                                width: dlcListCol.width
                                height: 42
                                opacity: 0.62
                                topLeftRadius: first ? outerR : innerR
                                topRightRadius: first ? outerR : innerR
                                bottomLeftRadius: last ? outerR : innerR
                                bottomRightRadius: last ? outerR : innerR
                                color: Theme.withAlpha(Theme.surfaceContainerLow, 0.78)
                                border.width: 1
                                border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.spacingM
                                    anchors.rightMargin: Theme.spacingM
                                    spacing: Theme.spacingS
                                    DIcon {
                                        name: "lock"
                                        size: 18
                                        color: Theme.surfaceVariantText
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: modelData.name || modelData.id
                                        font.pixelSize: Theme.fontSizeSmall + 1
                                        color: Theme.surfaceVariantText
                                        elide: Text.ElideRight
                                        width: parent.width - 120
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    StyledText {
                                        text: modelData.price || I18n.tr("Not owned")
                                        font.pixelSize: Theme.fontSizeSmall
                                        color: Theme.surfaceVariantText
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    onGameChanged: {
        if (root.game?.id) {
            SoundService.playGameTune(root.game);
            fetchDlcs();
            fetchMedia();
        }
    }
    Component.onCompleted: {
        if (root.game?.id) {
            SoundService.playGameTune(root.game);
            fetchDlcs();
            fetchMedia();
        }
    }
    Component.onDestruction: {
        mediaPlayer.stop();
        SoundService.stopGameTune();
    }
}
