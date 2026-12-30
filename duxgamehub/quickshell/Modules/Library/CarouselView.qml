pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// One game at a time in front of its own artwork, with its neighbours along the bottom.
FocusScope {
    id: root

    focus: true

    property real topInset: 0
    property real bottomInset: 0
    property var games: []
    property string filterKey: ""
    property int startIndex: 0
    property bool _syncingModel: false
    readonly property var picked: games[Math.max(0, Math.min(list.currentIndex, games.length - 1))] ?? null
    readonly property var game: picked ? Games.find(picked.id) ?? picked : null
    onGameChanged: {
        const g = game;
        if (g && (!g.developer || (g.gone && !g.requiredSize) || (!g.gone && !g.sizeBytes)))
            Backend.call("games.fetchDetails", { "id": g.id });
    }
    readonly property real coverHeight: Math.round(Math.max(120, Math.min((height - topInset) * 0.48, (SettingsData.fsCoverSize || 210) * 1.45)))

    signal searchRequested
    signal bottomBarRequested
    signal appMenuRequested
    signal keyPressed
    signal opened(string id)
    signal selected(int index)
    signal menuRequested(var game, Item card)
    property string menuGameId: ""
    property var _pendingMenuGame: null

    Timer {
        id: menuOpenDelay
        interval: 340
        repeat: false
        onTriggered: {
            const card = list.currentItem;
            const g = root._pendingMenuGame;
            root._pendingMenuGame = null;
            if (card && g)
                root.menuRequested(g, card);
        }
    }

    function openMenu() {
        const card = list.currentItem;
        if (card)
            menuRequested(game, card);
    }

    function select(index) {
        if (list.count <= 0)
            return;
        const clamped = Math.max(0, Math.min(index, list.count - 1));
        _syncingModel = true;
        list.currentIndex = clamped;
        list.positionViewAtIndex(clamped, ListView.SnapPosition);
        _syncingModel = false;
    }

    function step(by) {
        if (list.count <= 0)
            return;
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + by));
    }

    onFilterKeyChanged: {
        filterSwapAnim.restart();
    }

    onGamesChanged: {
        _syncingModel = true;
        Qt.callLater(() => {
            if (list.count > 0) {
                const target = Math.max(0, Math.min(root.startIndex, list.count - 1));
                list.currentIndex = target;
                list.positionViewAtIndex(target, ListView.SnapPosition);
            }
            _syncingModel = false;
        });
    }

    ParallelAnimation {
        id: filterSwapAnim
        NumberAnimation {
            target: list
            property: "opacity"
            from: 0.35
            to: 1.0
            duration: 240
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: listShift
            property: "y"
            from: 18
            to: 0
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    Backdrop {
        anchors.fill: parent
        game: root.game
    }

    WheelHandler {
        property real turned: 0

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        orientation: Qt.Vertical
        onWheel: event => {
            const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
            turned = Math.sign(turned) === -Math.sign(delta) ? delta : turned + delta;
            const steps = Math.trunc(turned / 120);
            if (steps === 0)
                return;
            turned -= steps * 120;
            root.step(-steps);
        }
    }

    function libraryBadgeUrl(g) {
        const l = (g?.launcher || "").toLowerCase();
        const base = "../../Assets/library-badges/";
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

    // When Solaris detail panel is enabled, MainWindow hosts the single persistent GameTitle so entering
    // GamePage never unmounts or reloads the logo (identical to the shared backdrop transition).
    GameTitle {
        visible: false
        anchors.left: parent.left
        anchors.leftMargin: Math.round(parent.width * 0.10)
        anchors.top: parent.top
        anchors.topMargin: Math.round(parent.height * 0.13)
        width: Math.min(parent.width * 0.36, 720)
        logoHeight: Math.max(110, Math.min(280, Math.round(parent.height * 0.28)))
        game: root.game
        z: 4
    }

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: list.top
        anchors.leftMargin: Theme.spacingXL * 2
        anchors.rightMargin: Theme.spacingXL * 2
        anchors.bottomMargin: Theme.spacingL
        spacing: Theme.spacingS

        GameTitle {
            visible: !SettingsData.solarisDetailPanel
            width: Math.min(parent.width, 640)
            logoHeight: Math.max(48, Math.min(160, (root.height - root.topInset - root.coverHeight) * 0.38))
            game: root.game
        }

        // Store library badge + playtime on line 1, split [Year | Studio] pill on line 2
        Column {
            spacing: Theme.spacingXS

            Row {
                spacing: Theme.spacingM

                Item {
                    id: badgeBox
                    readonly property string badgeSrc: root.libraryBadgeUrl(root.game)
                    visible: badgeSrc !== "" && SettingsData.showStoreLogo
                    anchors.verticalCenter: parent.verticalCenter
                    width: badgeImg.implicitWidth > 0 ? Math.min(200, Math.round(badgeImg.implicitWidth * (36 / badgeImg.implicitHeight))) : 120
                    height: 36

                    Image {
                        id: badgeImg
                        anchors.fill: parent
                        source: badgeBox.badgeSrc
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: badgeImg
                        source: badgeImg
                        colorization: 1.0
                        colorizationColor: Theme.surfaceText
                    }
                }

                StyledText {
                    readonly property string summaryText: {
                        if (!root.game) return "";
                        if (Games.isRunning(root.game.id ?? "")) return I18n.tr("Playing");
                        const parts = [];
                        if (SettingsData.showCarouselPlaytime)
                            parts.push(I18n.tr("%1 played").arg(Games.playtime(root.game)));
                        if (SettingsData.showCarouselLastPlayed && root.game.lastPlayed)
                            parts.push(Games.lastPlayed(root.game));
                        return parts.join(" · ");
                    }
                    visible: summaryText !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: summaryText
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Games.isRunning(root.game?.id ?? "") ? Theme.tertiary : Theme.surfaceVariantText
                }
            }

            Row {
                spacing: Theme.spacingM

                Rectangle {
                    id: metaPill
                    readonly property string rawDate: root.game?.releaseDate || ""
                    readonly property var yearMatch: rawDate.match(/\b(19|20)\d{2}\b/)
                    readonly property string yr: yearMatch ? yearMatch[0] : ""
                    readonly property string dev: root.game?.developer || ""
                    visible: yr !== "" || dev !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: metaBadgeRow.implicitWidth
                    height: 28
                    radius: 6
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Row {
                        id: metaBadgeRow
                        height: parent.height
                        spacing: 0

                        Rectangle {
                            visible: metaPill.yr !== ""
                            width: yrTxt.implicitWidth + 18
                            height: parent.height
                            topLeftRadius: 6
                            bottomLeftRadius: 6
                            topRightRadius: metaPill.dev !== "" ? 0 : 6
                            bottomRightRadius: metaPill.dev !== "" ? 0 : 6
                            color: Theme.withAlpha(Theme.surfaceContainer, Math.max(0.55, ((SettingsData.fsUiTransparency ?? 65) / 100) * 0.92))

                            StyledText {
                                id: yrTxt
                                anchors.centerIn: parent
                                text: metaPill.yr
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }
                        }

                        Rectangle {
                            visible: metaPill.dev !== ""
                            width: devTxt.implicitWidth + 18
                            height: parent.height
                            topLeftRadius: metaPill.yr !== "" ? 0 : 6
                            bottomLeftRadius: metaPill.yr !== "" ? 0 : 6
                            topRightRadius: 6
                            bottomRightRadius: 6
                            color: Theme.withAlpha(Theme.surfaceContainerHighest, Math.min(0.95, ((SettingsData.fsUiTransparency ?? 65) / 100) + 0.22))

                            StyledText {
                                id: devTxt
                                anchors.centerIn: parent
                                text: metaPill.dev
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                            }
                        }
                    }
                }
            }
        }
    }

    // Compact Age Rating badge + genre tags (bottom-right above carousel covers)
    Column {
        id: rightMetaCol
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
        readonly property var tagList: {
            const g = root.game?.genres ?? [];
            const t = root.game?.tags ?? [];
            const merged = [];
            for (let i = 0; i < g.length && merged.length < 4; i++) {
                const s = String(g[i] ?? "").trim();
                if (s && !merged.includes(s)) merged.push(s);
            }
            for (let i = 0; i < t.length && merged.length < 4; i++) {
                const s = String(t[i] ?? "").trim();
                if (s && !merged.includes(s)) merged.push(s);
            }
            return merged;
        }
        visible: ageText !== "" || tagList.length > 0
        anchors.right: parent.right
        anchors.bottom: list.top
        anchors.rightMargin: Theme.spacingXL * 2
        anchors.bottomMargin: Theme.spacingL
        spacing: Theme.spacingS
        z: 5

        Rectangle {
            visible: rightMetaCol.ageText !== ""
            anchors.right: parent.right
            width: Math.max(40, ageLabel.implicitWidth + 16)
            height: 40
            radius: 8
            color: {
                if (rightMetaCol.ageNum >= 17) return "#ff4d4f";
                if (rightMetaCol.ageNum >= 15) return "#ff8c2a";
                if (rightMetaCol.ageNum >= 10) return "#ffcc33";
                return "#66cc33";
            }

            StyledText {
                id: ageLabel
                anchors.centerIn: parent
                text: rightMetaCol.ageText
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Bold
                color: "#111111"
            }
        }

        Row {
            readonly property bool shown: SettingsData.showCarouselTags && rightMetaCol.tagList.length > 0
            height: 22
            opacity: shown ? 1 : 0
            scale: shown ? 1.0 : 0.94
            anchors.right: parent.right
            spacing: Theme.spacingXS

            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: rightMetaCol.tagList

                Rectangle {
                    required property string modelData
                    width: tagTxt.implicitWidth + 14
                    height: 22
                    radius: 5
                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)

                    StyledText {
                        id: tagTxt
                        anchors.centerIn: parent
                        text: modelData
                        font.pixelSize: 11
                        color: Theme.surfaceText
                    }
                }
            }
        }
    }

    ListView {
        id: list

        transform: Translate {
            id: listShift
            y: 0
        }

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spacingL + Gamepad.hintsHeight + root.bottomInset
        Behavior on anchors.bottomMargin {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }
        height: root.coverHeight + Theme.spacingL
        orientation: ListView.Horizontal
        spacing: Theme.spacingM
        focus: true
        keyNavigationEnabled: true
        boundsBehavior: Flickable.StopAtBounds
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: Theme.spacingXL * 2
        preferredHighlightEnd: preferredHighlightBegin + root.coverHeight / 1.5
        highlightMoveDuration: Theme.animationsEnabled ? 300 : 0
        highlightMoveVelocity: -1
        cacheBuffer: 400
        model: ScriptModel {
            values: root.games
            objectProp: "id"
        }

        Component.onCompleted: {
            if (count > 0) {
                currentIndex = Math.max(0, Math.min(root.startIndex, count - 1));
                positionViewAtIndex(currentIndex, ListView.SnapPosition);
            }
            currentIndexChanged.connect(() => {
                if (!root._syncingModel && currentIndex >= 0)
                    root.selected(currentIndex);
            });
        }

        Keys.onPressed: event => {
            root.keyPressed();
            event.accepted = false;
        }

        Keys.onUpPressed: event => {
            root.keyPressed();
            event.accepted = true;
            root.searchRequested();
        }

        Keys.onDownPressed: event => {
            root.keyPressed();
            event.accepted = true;
            root.bottomBarRequested();
        }

        Keys.onEscapePressed: event => {
            root.keyPressed();
            event.accepted = true;
            root.appMenuRequested();
        }

        Keys.onReturnPressed: {
            if (root.game)
                root.opened(root.game.id);
        }

        delegate: Item {
            id: slot

            required property var modelData
            required property int index
            readonly property bool current: ListView.isCurrentItem

            width: Math.round(root.coverHeight / 1.5)
            height: list.height
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name

            Item {
                id: card

                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingS
                width: parent.width
                height: root.coverHeight
                transformOrigin: Item.Bottom
                scale: slot.current ? 1 : 0.86

                Behavior on scale {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: Theme.mediumDuration
                        easing.type: Easing.OutCubic
                    }
                }

                ClippingRectangle {
                    id: cover
                    anchors.fill: parent
                    radius: SettingsData.fsCoverRadius ?? Theme.cornerRadiusL
                    color: Theme.cardSurface

                    GameArt {
                        anchors.fill: parent
                        game: Games.find(slot.modelData.id) ?? slot.modelData
                        kind: "grid"
                        iconSize: Math.round(parent.width * 0.45)
                    }

                    // Always darken uninstalled games even in light mode; progressively undarken while installing.
                    Rectangle {
                        readonly property var dl: Downloads.find(slot.modelData.name)
                        readonly property bool inst: Downloads.isWorking(dl)
                        readonly property real pct: (inst && dl.total > 0) ? Math.max(0, Math.min(1, dl.done / dl.total)) : 0
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: inst ? parent.height * (1 - pct) : parent.height
                        color: "#000000"
                        opacity: (Games.find(slot.modelData.id) ?? slot.modelData)?.gone ? (inst ? 0.55 : 0.45) : 0
                        visible: opacity > 0
                        Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                        opacity: slot.current ? 0 : hover.hovered && !Gamepad.pointerless ? Math.min(0.2, (SettingsData.carouselUnfocusedDim ?? 0) / 400) : Math.max(0, Math.min(0.8, (SettingsData.carouselUnfocusedDim ?? 0) / 100))

                        Behavior on opacity {
                            enabled: Theme.animationsEnabled
                            NumberAnimation {
                                duration: Theme.expressiveDurations.expressiveFastEffects
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -Theme.currentRingRoom
                    radius: cover.radius + Theme.currentRingRoom
                    color: "transparent"
                    border.width: Theme.currentRingWidth
                    border.color: Theme.focusRingColor
                    visible: (slot.current && list.activeFocus && Gamepad.pointerless) || (root.menuGameId !== "" && slot.modelData?.id === root.menuGameId)
                }
            }

            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: {
                    list.forceActiveFocus();
                    if (slot.current) {
                        menuOpenDelay.stop();
                        root.menuRequested(slot.modelData, slot);
                    } else {
                        list.currentIndex = slot.index;
                        root._pendingMenuGame = slot.modelData;
                        menuOpenDelay.restart();
                    }
                }
            }

            TapHandler {
                onTapped: {
                    list.forceActiveFocus();
                    if (slot.current)
                        root.opened(slot.modelData.id);
                    else
                        list.currentIndex = slot.index;
                }
            }
        }
    }
}
