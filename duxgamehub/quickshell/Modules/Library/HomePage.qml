pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

FocusScope {
    id: root
    focus: visible

    signal gameOpened(string id)
    signal wrappedRequested()
    signal bottomBarRequested()
    signal appMenuRequested()

    property real bottomInset: 0
    property real topInset: 96

    readonly property var allGames: Games.games || []

    // Focus sections:
    // 0 = Wrapped button (top right)
    // 1 = Category/genre horizontal shelves
    // 2 = Most Played interactive donut ring chart
    // 3 = Recently Played cover strip
    property int focusSection: 3
    property int genreIndex: 0
    property int genreGameIndex: 0
    property int mostIndex: 0
    property int recentIndex: 0
    property bool keyed: false
    property var activeHomeGame: null

    function setActiveGame(game) {
        if (!game)
            return;
        if (activeHomeGame?.id === game.id)
            return;
        activeHomeGame = game;
        SoundService.scheduleCarouselTune(game);
    }

    function genreIcon(name) {
        const low = String(name || "").toLowerCase();
        if (low.includes("rated")) return "star";
        if (low.includes("action")) return "swords";
        if (low.includes("adventure")) return "explore";
        if (low.includes("rpg") || low.includes("role")) return "auto_fix_high";
        if (low.includes("shoot") || low.includes("fps")) return "my_location";
        if (low.includes("strateg") || low.includes("tactic")) return "psychology";
        if (low.includes("puzzle")) return "extension";
        if (low.includes("racing") || low.includes("driv")) return "directions_car";
        if (low.includes("sport")) return "sports_soccer";
        if (low.includes("indie")) return "auto_awesome";
        if (low.includes("sim")) return "precision_manufacturing";
        if (low.includes("platform")) return "directions_run";
        if (low.includes("horror") || low.includes("surviv")) return "warning";
        if (low.includes("fight")) return "sports_mma";
        if (low.includes("arcade")) return "videogame_asset";
        if (low.includes("casual")) return "coffee";
        if (low.includes("card")) return "style";
        return "category";
    }

    readonly property var ringColors: ["#59a9ff", "#58d68d", "#ffb74d", "#f06292", "#ba68c8", "#4dd0e1"]

    readonly property var topGenres: {
        const highlyRated = allGames
            .filter(g => g && !g.hidden && ((g.rating || 0) >= 90))
            .slice()
            .sort((a, b) => (b.rating || 0) - (a.rating || 0))
            .slice(0, 6);
        const buckets = {};
        for (const g of allGames) {
            if (!g || g.hidden)
                continue;
            const gs = g.genres || [];
            for (const raw of gs) {
                const name = String(raw || "").trim();
                if (!name)
                    continue;
                if (!buckets[name])
                    buckets[name] = [];
                buckets[name].push(g);
            }
        }
        const shelves = Object.keys(buckets)
            .map(name => ({ "name": name, "games": buckets[name].slice(0, 6) }))
            .filter(b => b.games.length >= 2)
            .sort((a, b) => b.games.length - a.games.length)
            .slice(0, highlyRated.length > 0 ? 7 : 8);
        return highlyRated.length > 0
            ? [{ "name": I18n.tr("Highly Rated"), "games": highlyRated }].concat(shelves)
            : shelves;
    }

    readonly property var mostPlayed: {
        return allGames
            .filter(g => g && !g.hidden && ((g.playtimeSeconds || g.playtime || 0) > 0))
            .slice()
            .sort((a, b) => (b.playtimeSeconds || b.playtime || 0) - (a.playtimeSeconds || a.playtime || 0))
            .slice(0, 5);
    }

    readonly property real mostPlayedTotal: {
        let sum = 0;
        for (const g of mostPlayed)
            sum += Math.max(1, g.playtimeSeconds || g.playtime || 0);
        return Math.max(1, sum);
    }

    readonly property var mostPlayedSegments: {
        const list = mostPlayed;
        const tot = mostPlayedTotal;
        const gap = 0.055;
        let angle = -Math.PI / 2;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const g = list[i];
            const val = Math.max(1, g.playtimeSeconds || g.playtime || 0);
            const span = Math.max(0.08, (val / tot) * (Math.PI * 2) - gap);
            const start = angle + gap / 2;
            const end = start + span;
            const mid = (start + end) / 2;
            out.push({
                "index": i,
                "game": g,
                "start": start,
                "end": end,
                "mid": mid,
                "color": ringColors[i % ringColors.length],
                "pct": Math.round((val / tot) * 100)
            });
            angle += (val / tot) * (Math.PI * 2);
        }
        return out;
    }

    readonly property var recentlyPlayed: {
        return allGames
            .filter(g => g && !g.hidden && g.lastPlayed)
            .slice()
            .sort((a, b) => String(b.lastPlayed || "").localeCompare(String(a.lastPlayed || "")))
            .slice(0, 14);
    }

    readonly property var achievementGames: {
        return allGames
            .filter(g => g && !g.hidden && (g.achievementsTotal || 0) > 0)
            .slice()
            .sort((a, b) => ((b.achievementsUnlocked || 0) / Math.max(1, b.achievementsTotal || 1)) - ((a.achievementsUnlocked || 0) / Math.max(1, a.achievementsTotal || 1)))
            .slice(0, 5);
    }

    readonly property int totalGamesCount: allGames.filter(g => g && !g.hidden).length
    readonly property int installedCount: allGames.filter(g => g && !g.hidden && !g.gone).length
    readonly property real totalHours: Math.round(allGames.reduce((sum, g) => sum + ((g?.playtimeSeconds || g?.playtime || 0) / 3600), 0))
    readonly property int totalUnlocked: allGames.reduce((sum, g) => sum + (g?.achievementsUnlocked || 0), 0)
    readonly property int totalAchievements: allGames.reduce((sum, g) => sum + (g?.achievementsTotal || 0), 0)
    readonly property int achievementPct: totalAchievements > 0 ? Math.round((totalUnlocked / totalAchievements) * 100) : 0

    function scrollVerticalTo(yTarget) {
        const clamped = Math.max(0, Math.min(Math.max(0, scroll.contentHeight - scroll.height), yTarget));
        if (!Theme.animationsEnabled) {
            vertScrollAnim.stop();
            scroll.contentY = clamped;
            return;
        }
        vertScrollAnim.stop();
        vertScrollAnim.from = scroll.contentY;
        vertScrollAnim.to = clamped;
        vertScrollAnim.start();
    }

    function scrollGenreTo(xTarget) {
        const maxScroll = Math.max(0, genreFlick.contentWidth - genreFlick.width);
        const clamped = Math.max(0, Math.min(maxScroll, xTarget));
        if (!Theme.animationsEnabled) {
            genreScrollAnim.stop();
            genreFlick.contentX = clamped;
            return;
        }
        genreScrollAnim.stop();
        genreScrollAnim.from = genreFlick.contentX;
        genreScrollAnim.to = clamped;
        genreScrollAnim.start();
    }

    function ensureGenreGameVisible() {
        const shelf = genreRepeater.itemAt(genreIndex);
        if (!shelf)
            return;
        // Keep the current category pinned until moving past its last game into the next category.
        scrollGenreTo(Math.max(0, shelf.x - Theme.spacingXL * 2));
    }

    function syncRecentCarousel() {
        if (recentList.count <= 0)
            return;
        const clamped = Math.max(0, Math.min(recentList.count - 1, recentIndex));
        recentIndex = clamped;
        recentList.currentIndex = clamped;
    }

    function moveFocus(dir) {
        keyed = true;
        if (dir === "up") {
            if (focusSection === 3) {
                focusSection = mostPlayed.length > 0 ? 2 : (topGenres.length > 0 ? 1 : 0);
                scrollVerticalTo(focusSection === 2 ? 260 : 0);
                SoundService.playNav();
            } else if (focusSection === 2) {
                focusSection = topGenres.length > 0 ? 1 : 0;
                scrollVerticalTo(0);
                SoundService.playNav();
            } else if (focusSection === 1) {
                focusSection = 0;
                scrollVerticalTo(0);
                SoundService.playNav();
            }
        } else if (dir === "down") {
            if (focusSection === 0) {
                focusSection = topGenres.length > 0 ? 1 : (mostPlayed.length > 0 ? 2 : (recentlyPlayed.length > 0 ? 3 : 0));
                scrollVerticalTo(0);
                SoundService.playNav();
            } else if (focusSection === 1) {
                if (mostPlayed.length > 0) {
                    focusSection = 2;
                    scrollVerticalTo(260);
                } else if (recentlyPlayed.length > 0) {
                    focusSection = 3;
                    syncRecentCarousel();
                    scrollVerticalTo(scroll.contentHeight);
                } else {
                    root.bottomBarRequested();
                }
                SoundService.playNav();
            } else if (focusSection === 2) {
                if (recentlyPlayed.length > 0) {
                    focusSection = 3;
                    syncRecentCarousel();
                    scrollVerticalTo(scroll.contentHeight);
                } else {
                    root.bottomBarRequested();
                }
                SoundService.playNav();
            } else {
                root.bottomBarRequested();
            }
        } else if (dir === "left") {
            if (focusSection === 1 && topGenres.length > 0) {
                if (genreGameIndex > 0) {
                    genreGameIndex--;
                } else if (genreIndex > 0) {
                    genreIndex--;
                    genreGameIndex = Math.max(0, topGenres[genreIndex].games.length - 1);
                }
                ensureGenreGameVisible();
                setActiveGame(topGenres[genreIndex]?.games[genreGameIndex]);
                SoundService.playNav();
            } else if (focusSection === 2 && mostPlayed.length > 0) {
                mostIndex = (mostIndex - 1 + mostPlayed.length) % mostPlayed.length;
                setActiveGame(mostPlayed[mostIndex]);
                SoundService.playNav();
            } else if (focusSection === 3 && recentIndex > 0) {
                recentIndex--;
                syncRecentCarousel();
                setActiveGame(recentlyPlayed[recentIndex]);
                SoundService.playNav();
            }
        } else if (dir === "right") {
            if (focusSection === 1 && topGenres.length > 0) {
                const maxG = Math.max(0, topGenres[genreIndex].games.length - 1);
                if (genreGameIndex < maxG) {
                    genreGameIndex++;
                } else if (genreIndex < topGenres.length - 1) {
                    genreIndex++;
                    genreGameIndex = 0;
                }
                ensureGenreGameVisible();
                setActiveGame(topGenres[genreIndex]?.games[genreGameIndex]);
                SoundService.playNav();
            } else if (focusSection === 2 && mostPlayed.length > 0) {
                mostIndex = (mostIndex + 1) % mostPlayed.length;
                setActiveGame(mostPlayed[mostIndex]);
                SoundService.playNav();
            } else if (focusSection === 3 && recentIndex < recentlyPlayed.length - 1) {
                recentIndex++;
                syncRecentCarousel();
                setActiveGame(recentlyPlayed[recentIndex]);
                SoundService.playNav();
            }
        } else if (dir === "accept") {
            if (focusSection === 0) {
                root.wrappedRequested();
            } else if (focusSection === 1 && topGenres[genreIndex]?.games[genreGameIndex]) {
                root.gameOpened(topGenres[genreIndex].games[genreGameIndex].id);
            } else if (focusSection === 2 && mostPlayed[mostIndex]) {
                root.gameOpened(mostPlayed[mostIndex].id);
            } else if (focusSection === 3 && recentlyPlayed[recentIndex]) {
                root.gameOpened(recentlyPlayed[recentIndex].id);
            }
        }
    }

    Keys.priority: Keys.BeforeItem
    Keys.onUpPressed: event => { moveFocus("up"); event.accepted = true; }
    Keys.onDownPressed: event => { moveFocus("down"); event.accepted = true; }
    Keys.onLeftPressed: event => { moveFocus("left"); event.accepted = true; }
    Keys.onRightPressed: event => { moveFocus("right"); event.accepted = true; }
    Keys.onReturnPressed: event => { moveFocus("accept"); event.accepted = true; }
    Keys.onEnterPressed: event => { moveFocus("accept"); event.accepted = true; }
    Keys.onEscapePressed: event => { root.appMenuRequested(); event.accepted = true; }

    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.hostSurface, 0.72)
    }

    // Wrapped button positioned right below the top-right clock pill
    Item {
        id: wrappedAnchor
        anchors.top: parent.top
        anchors.topMargin: 72
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingM
        width: wrappedBtn.implicitWidth
        height: wrappedBtn.implicitHeight
        z: 15

        DButton {
            id: wrappedBtn
            text: I18n.tr("Wrapped")
            iconName: "auto_awesome"
            variant: "filled"
            buttonHeight: 38
            onClicked: root.wrappedRequested()
        }

        Rectangle {
            anchors.fill: wrappedBtn
            anchors.margins: -3
            radius: 22
            color: "transparent"
            border.width: Theme.currentRingWidth
            border.color: Theme.focusRingColor
            visible: root.keyed && root.focusSection === 0
        }
    }

    Flickable {
        id: scroll
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: recentList.top
        contentWidth: width
        contentHeight: contentCol.implicitHeight + Theme.spacingXL
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: vertScrollAnim.stop()

        NumberAnimation {
            id: vertScrollAnim
            target: scroll
            property: "contentY"
            duration: 300
            easing.type: Easing.OutCubic
        }

        Column {
            id: contentCol
            width: parent.width - Theme.spacingXL * 2
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 120
            spacing: Theme.spacingXL

            // Full-width scrollable horizontal category shelves (matches bottom carousel feel & gaps)
            Flickable {
                id: genreFlick
                visible: root.topGenres.length > 0
                x: -(contentCol.x)
                width: root.width
                height: 242
                contentWidth: genreRow.implicitWidth + Theme.spacingXL * 4
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                onMovementStarted: genreScrollAnim.stop()

                NumberAnimation {
                    id: genreScrollAnim
                    target: genreFlick
                    property: "contentX"
                    duration: 300
                    easing.type: Easing.OutCubic
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : (event.modifiers & Qt.ShiftModifier ? event.angleDelta.y : 0);
                        if (dx !== 0) {
                            root.scrollGenreTo(genreFlick.contentX - dx * 1.4);
                            event.accepted = true;
                        } else {
                            event.accepted = false;
                        }
                    }
                }

                Row {
                    id: genreRow
                    x: Theme.spacingXL * 2
                    y: 4
                    spacing: Theme.spacingXL

                    Repeater {
                        id: genreRepeater
                        model: root.topGenres

                        Column {
                            id: genreShelf
                            required property var modelData
                            required property int index
                            readonly property int shelfIdx: index
                            spacing: Theme.spacingS

                            Row {
                                spacing: Theme.spacingXS

                                DIcon {
                                    name: root.genreIcon(genreShelf.modelData.name)
                                    size: 20
                                    color: (root.keyed && root.focusSection === 1 && root.genreIndex === genreShelf.shelfIdx) ? Theme.primary : Theme.surfaceText
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                StyledText {
                                    text: genreShelf.modelData.name
                                    font.pixelSize: Theme.fontSizeLarge * 1.15
                                    font.weight: Font.Bold
                                    color: (root.keyed && root.focusSection === 1 && root.genreIndex === genreShelf.shelfIdx) ? Theme.primary : Theme.surfaceText
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                spacing: Theme.spacingM

                                Repeater {
                                    model: modelData.games

                                    Item {
                                        id: gSlot
                                        required property var modelData
                                        required property int index
                                        readonly property bool focused: root.keyed && root.focusSection === 1 && root.genreIndex === genreShelf.shelfIdx && root.genreGameIndex === index
                                        width: 124
                                        height: 186
                                        z: focused ? 10 : 1
                                        transformOrigin: Item.Bottom
                                        scale: focused ? 1 : 0.86

                                        Behavior on scale {
                                            enabled: Theme.animationsEnabled
                                            NumberAnimation {
                                                duration: Theme.mediumDuration
                                                easing.type: Easing.OutCubic
                                            }
                                        }

                                        ClippingRectangle {
                                            anchors.fill: parent
                                            radius: SettingsData.fsCoverRadius ?? 10
                                            color: Theme.cardSurface

                                            GameArt {
                                                anchors.fill: parent
                                                game: gSlot.modelData
                                                kind: "grid"
                                                iconSize: 42
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                color: "#000000"
                                                opacity: gSlot.focused ? 0 : Math.max(0, Math.min(0.8, (SettingsData.carouselUnfocusedDim ?? 0) / 100))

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
                                            radius: (SettingsData.fsCoverRadius ?? 10) + Theme.currentRingRoom
                                            color: "transparent"
                                            border.width: Theme.currentRingWidth
                                            border.color: Theme.focusRingColor
                                            opacity: gSlot.focused ? 1 : 0

                                            Behavior on opacity {
                                                enabled: Theme.animationsEnabled
                                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: root.setActiveGame(gSlot.modelData)
                                            onClicked: root.gameOpened(gSlot.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Middle 3-column stats section (matching reference layout, balanced top/bottom gap)
            RowLayout {
                id: statsRow
                readonly property real cardH: Math.max(380, scroll.height - 120 - (genreFlick.visible ? genreFlick.height + Theme.spacingXL : 0) - recentHeader.height - Theme.spacingXL - Theme.spacingM)
                width: parent.width
                spacing: Theme.spacingL

                // Left: Most Played (glossy hollow ring + white inner disc + larger legend list)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: statsRow.cardH
                    radius: Theme.cornerRadiusXL
                    color: Theme.withAlpha(Theme.surfaceContainer, 0.78)
                    border.width: (root.keyed && root.focusSection === 2) ? Theme.currentRingWidth : 1
                    border.color: (root.keyed && root.focusSection === 2) ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Column {
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingM

                        Row {
                            spacing: Theme.spacingXS
                            DIcon { name: "sports_esports"; size: 22; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText {
                                text: I18n.tr("Most Played")
                                font.pixelSize: Theme.fontSizeLarge * 1.15
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        RowLayout {
                            width: parent.width
                            height: parent.height - 48
                            spacing: Theme.spacingXL

                            // Large glossy segmented donut ring (matching ref image)
                            Item {
                                id: ringBox
                                readonly property real ringDim: Math.max(260, Math.min(340, parent.height - 4))
                                property int prevIndex: root.mostIndex
                                property real animT: 1.0
                                Layout.preferredWidth: ringDim
                                Layout.preferredHeight: ringDim
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

                                onVisibleChanged: donutCanvas.requestPaint()

                                NumberAnimation {
                                    id: ringAnim
                                    target: ringBox
                                    property: "animT"
                                    from: 0.0
                                    to: 1.0
                                    duration: Theme.animationsEnabled ? 260 : 0
                                    easing.type: Easing.OutCubic
                                }

                                onAnimTChanged: donutCanvas.requestPaint()

                                Canvas {
                                    id: donutCanvas
                                    anchors.fill: parent
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const outerR = Math.min(width, height) / 2 - 10;
                                        const thick = Math.round(outerR * 0.27);
                                        const r = outerR - thick / 2;
                                        const gradEnd = ["#f472b6", "#38bdf8", "#a78bfa", "#34d399", "#fbbf24"];

                                        // Soft frosted outer halo behind ring
                                        ctx.save();
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
                                        ctx.strokeStyle = "rgba(255,255,255,0.45)";
                                        ctx.lineWidth = thick + 8;
                                        ctx.stroke();
                                        ctx.restore();

                                        const segs = root.mostPlayedSegments;
                                        for (let i = 0; i < segs.length; i++) {
                                            const s = segs[i];
                                            let w = 0.0;
                                            if (i === root.mostIndex && i === ringBox.prevIndex)
                                                w = 1.0;
                                            else if (i === root.mostIndex)
                                                w = ringBox.animT;
                                            else if (i === ringBox.prevIndex)
                                                w = 1.0 - ringBox.animT;

                                            const sx = cx + Math.cos(s.start) * r;
                                            const sy = cy + Math.sin(s.start) * r;
                                            const ex = cx + Math.cos(s.end) * r;
                                            const ey = cy + Math.sin(s.end) * r;
                                            const grad = ctx.createLinearGradient(sx, sy, ex, ey);
                                            grad.addColorStop(0, s.color);
                                            grad.addColorStop(1, gradEnd[i % gradEnd.length]);

                                            ctx.save();
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, s.start, s.end, false);
                                            ctx.strokeStyle = grad;
                                            ctx.lineWidth = thick + w * 6;
                                            ctx.lineCap = "butt";
                                            ctx.globalAlpha = 0.84 + w * 0.16;
                                            if (w > 0.02) {
                                                ctx.shadowColor = s.color;
                                                ctx.shadowBlur = 18 * w;
                                            }
                                            ctx.stroke();
                                            ctx.restore();
                                        }

                                        // Subtle inner glass edge ring
                                        ctx.save();
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r - thick / 2 - 4, 0, Math.PI * 2, false);
                                        ctx.strokeStyle = "rgba(255,255,255,0.55)";
                                        ctx.lineWidth = 2;
                                        ctx.stroke();
                                        ctx.restore();
                                    }
                                }

                                Connections {
                                    target: root
                                    function onMostIndexChanged() {
                                        if (ringBox.prevIndex !== root.mostIndex) {
                                            ringAnim.stop();
                                            ringBox.animT = 0.0;
                                            ringAnim.start();
                                            ringTimer.restart();
                                        }
                                        donutCanvas.requestPaint();
                                    }
                                    function onMostPlayedSegmentsChanged() { donutCanvas.requestPaint(); }
                                }

                                Timer {
                                    id: ringTimer
                                    interval: 270
                                    onTriggered: ringBox.prevIndex = root.mostIndex
                                }

                                // Inner circular frosted disc matching ref image
                                Rectangle {
                                    readonly property real discDim: ringBox.ringDim * 0.56
                                    anchors.centerIn: parent
                                    width: discDim
                                    height: discDim
                                    radius: discDim / 2
                                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.88)
                                    border.width: 2
                                    border.color: Theme.withAlpha("#ffffff", 0.55)

                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 18
                                        spacing: 6

                                        ClippingRectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: Math.round(parent.width * 0.58)
                                            height: Math.round(parent.width * 0.58)
                                            radius: width / 2
                                            color: Theme.surfaceContainer

                                            GameArt {
                                                anchors.fill: parent
                                                game: root.mostPlayed[root.mostIndex] ?? null
                                                kind: "grid"
                                                iconSize: 32
                                            }
                                        }

                                        StyledText {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: root.mostPlayed[root.mostIndex]?.name ?? ""
                                            font.pixelSize: Theme.fontSizeMedium
                                            font.weight: Font.Bold
                                            color: Theme.surfaceText
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                        }

                                        StyledText {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: root.mostPlayed[root.mostIndex] ? Games.playtime(root.mostPlayed[root.mostIndex]) : ""
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.Bold
                                            color: root.ringColors[root.mostIndex % root.ringColors.length]
                                        }
                                    }
                                }
                            }

                            // Vertical legend list on the right (larger covers & titles)
                            Column {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 10

                                Repeater {
                                    model: root.mostPlayed

                                    Rectangle {
                                        id: legRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool active: root.mostIndex === index
                                        width: parent.width
                                        height: 60
                                        radius: 12
                                        color: active ? Theme.withAlpha(root.ringColors[index % root.ringColors.length], 0.16) : "transparent"

                                        Behavior on color {
                                            enabled: Theme.animationsEnabled
                                            ColorAnimation { duration: 160 }
                                        }

                                        Row {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 10
                                            spacing: 12

                                            ClippingRectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 40
                                                height: 52
                                                radius: 7
                                                color: Theme.surfaceContainerHighest

                                                GameArt {
                                                    anchors.fill: parent
                                                    game: legRow.modelData
                                                    kind: "grid"
                                                    iconSize: 18
                                                }
                                            }

                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - 62
                                                spacing: 2

                                                StyledText {
                                                    width: parent.width
                                                    text: legRow.modelData.name || ""
                                                    font.pixelSize: Theme.fontSizeMedium
                                                    font.weight: legRow.active ? Font.Bold : Font.DemiBold
                                                    color: Theme.surfaceText
                                                    elide: Text.ElideRight
                                                }

                                                StyledText {
                                                    text: Games.playtime(legRow.modelData)
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    font.weight: Font.Medium
                                                    color: legRow.active ? root.ringColors[legRow.index % root.ringColors.length] : Theme.surfaceVariantText
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: {
                                                root.mostIndex = legRow.index;
                                                root.setActiveGame(legRow.modelData);
                                                SoundService.playNav();
                                            }
                                            onClicked: root.gameOpened(legRow.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Center: Library Stats (2x2 inner cards)
                Rectangle {
                    Layout.preferredWidth: 400
                    Layout.preferredHeight: statsRow.cardH
                    radius: Theme.cornerRadiusXL
                    color: Theme.withAlpha(Theme.surfaceContainer, 0.78)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Column {
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingM

                        Row {
                            spacing: Theme.spacingXS
                            DIcon { name: "bar_chart"; size: 22; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText {
                                text: I18n.tr("Library Stats")
                                font.pixelSize: Theme.fontSizeLarge * 1.15
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        GridLayout {
                            width: parent.width
                            height: parent.height - 48
                            columns: 2
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            // Total Games tile
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 14
                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)

                                Row {
                                    anchors.top: parent.top
                                    anchors.topMargin: Theme.spacingM
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 6
                                    DIcon { name: "sports_esports"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: I18n.tr("Total Games"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 10
                                    spacing: 2
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: String(root.totalGamesCount); font.pixelSize: 34; font.weight: Font.Bold; color: Theme.surfaceText }
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.tr("Games in Library"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                }
                            }

                            // Installed tile
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 14
                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)

                                Row {
                                    anchors.top: parent.top
                                    anchors.topMargin: Theme.spacingM
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 6
                                    DIcon { name: "computer"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: I18n.tr("Installed"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 10
                                    spacing: 2
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: String(root.installedCount); font.pixelSize: 34; font.weight: Font.Bold; color: Theme.surfaceText }
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.tr("Games Installed"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                }
                            }

                            // Total Playtime tile
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 14
                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)

                                Row {
                                    anchors.top: parent.top
                                    anchors.topMargin: Theme.spacingM
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 6
                                    DIcon { name: "schedule"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: I18n.tr("Total Playtime"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 10
                                    spacing: 2
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.totalHours + " h"; font.pixelSize: 34; font.weight: Font.Bold; color: Theme.surfaceText }
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.tr("Played"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                                }
                            }

                            // Achievements tile
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 14
                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.62)

                                Row {
                                    anchors.top: parent.top
                                    anchors.topMargin: Theme.spacingM
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 6
                                    DIcon { name: "emoji_events"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                    StyledText { text: I18n.tr("Achievements"); font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 12
                                    width: parent.width - Theme.spacingM * 2
                                    spacing: 4
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: String(root.totalUnlocked); font.pixelSize: 34; font.weight: Font.Bold; color: Theme.surfaceText }
                                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: I18n.tr("Unlocked (%1%)").arg(root.achievementPct); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: parent.width
                                        height: 8
                                        radius: 4
                                        color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                                        Rectangle {
                                            width: parent.width * Math.min(1, root.achievementPct / 100)
                                            height: parent.height
                                            radius: 4
                                            color: Theme.primary
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right: Achievement Progress (larger covers, titles & thick colored bars)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: statsRow.cardH
                    radius: Theme.cornerRadiusXL
                    color: Theme.withAlpha(Theme.surfaceContainer, 0.78)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Column {
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingM

                        Row {
                            spacing: Theme.spacingXS
                            DIcon { name: "emoji_events"; size: 22; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText {
                                text: I18n.tr("Achievement Progress")
                                font.pixelSize: Theme.fontSizeLarge * 1.15
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 12

                            Repeater {
                                model: root.achievementGames

                                Item {
                                    id: achItem
                                    required property var modelData
                                    required property int index
                                    readonly property real pct: Math.min(1, (modelData.achievementsUnlocked || 0) / Math.max(1, modelData.achievementsTotal || 1))
                                    readonly property int pctInt: Math.round(pct * 100)
                                    readonly property color barColor: ["#6bd17b", "#59a9ff", "#6f7bf7", "#b07bf7", "#4dd0e1"][index % 5]
                                    width: parent.width
                                    height: 58

                                    Row {
                                        anchors.fill: parent
                                        spacing: 14

                                        ClippingRectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 42
                                            height: 54
                                            radius: 7
                                            color: Theme.surfaceContainerHighest

                                            GameArt {
                                                anchors.fill: parent
                                                game: achItem.modelData
                                                kind: "grid"
                                                iconSize: 18
                                            }
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 56
                                            spacing: 8

                                            Row {
                                                width: parent.width
                                                StyledText {
                                                    width: parent.width - 76
                                                    text: achItem.modelData.name || ""
                                                    font.pixelSize: Theme.fontSizeMedium
                                                    font.weight: Font.DemiBold
                                                    color: Theme.surfaceText
                                                    elide: Text.ElideRight
                                                }
                                                StyledText {
                                                    width: 76
                                                    horizontalAlignment: Text.AlignRight
                                                    text: (achItem.modelData.achievementsUnlocked || 0) + "/" + (achItem.modelData.achievementsTotal || 0)
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    font.weight: Font.Medium
                                                    color: Theme.surfaceVariantText
                                                }
                                            }

                                            Rectangle {
                                                width: parent.width
                                                height: 16
                                                radius: 8
                                                color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.75)

                                                Rectangle {
                                                    width: Math.max(achItem.pctInt > 0 ? 40 : 0, parent.width * achItem.pct)
                                                    height: parent.height
                                                    radius: 8
                                                    color: achItem.barColor

                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: achItem.pctInt + "%"
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold
                                                        color: "#ffffff"
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.setActiveGame(achItem.modelData)
                                        onClicked: root.gameOpened(achItem.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }

        }
    }

    // Recently Played anchored at the exact same position, size & scroll feel as CarouselView
    Row {
        id: recentHeader
        visible: root.recentlyPlayed.length > 0
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingXL * 2
        anchors.bottom: recentList.top
        anchors.bottomMargin: Theme.spacingXS
        spacing: Theme.spacingXS
        z: 5

        DIcon {
            name: "history"
            size: 22
            color: Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
        }

        StyledText {
            text: I18n.tr("Recently Played")
            font.pixelSize: Theme.fontSizeLarge * 1.15
            font.weight: Font.Bold
            color: Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    ListView {
        id: recentList
        readonly property real coverHeight: Math.round(Math.max(120, Math.min((root.height - root.topInset) * 0.48, (SettingsData.fsCoverSize || 210) * 1.45)))
        visible: root.recentlyPlayed.length > 0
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
        height: coverHeight + Theme.spacingL
        orientation: ListView.Horizontal
        spacing: Theme.spacingM
        boundsBehavior: Flickable.StopAtBounds
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: Theme.spacingXL * 2
        preferredHighlightEnd: preferredHighlightBegin + coverHeight / 1.5
        highlightMoveDuration: Theme.animationsEnabled ? 300 : 0
        highlightMoveVelocity: -1
        cacheBuffer: 400
        model: root.recentlyPlayed

        Component.onCompleted: {
            if (count > 0) {
                currentIndex = Math.max(0, Math.min(root.recentIndex, count - 1));
                positionViewAtIndex(currentIndex, ListView.SnapPosition);
            }
        }

        onCountChanged: {
            if (count > 0 && currentIndex < 0)
                currentIndex = 0;
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                if (Math.abs(delta) >= 60 && recentList.count > 0) {
                    const step = delta < 0 ? 1 : -1;
                    const next = Math.max(0, Math.min(recentList.count - 1, root.recentIndex + step));
                    if (next !== root.recentIndex) {
                        root.recentIndex = next;
                        recentList.currentIndex = next;
                        SoundService.playNav();
                    }
                    event.accepted = true;
                } else {
                    event.accepted = false;
                }
            }
        }

        delegate: Item {
            id: recentSlot
            required property var modelData
            required property int index
            readonly property bool focused: root.keyed && root.focusSection === 3 && root.recentIndex === index
            width: Math.round(recentList.coverHeight / 1.5)
            height: recentList.height

            Item {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingS
                width: parent.width
                height: recentList.coverHeight
                transformOrigin: Item.Bottom
                scale: recentSlot.ListView.isCurrentItem ? 1 : 0.86
                z: recentSlot.ListView.isCurrentItem ? 10 : 1

                Behavior on scale {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: Theme.mediumDuration
                        easing.type: Easing.OutCubic
                    }
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: SettingsData.fsCoverRadius ?? Theme.cornerRadiusL
                    color: Theme.cardSurface

                    GameArt {
                        anchors.fill: parent
                        game: recentSlot.modelData
                        kind: "grid"
                        iconSize: Math.round(parent.width * 0.45)
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                        opacity: recentSlot.ListView.isCurrentItem ? 0 : Math.max(0, Math.min(0.8, (SettingsData.carouselUnfocusedDim ?? 0) / 100))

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
                    radius: (SettingsData.fsCoverRadius ?? Theme.cornerRadiusL) + Theme.currentRingRoom
                    color: "transparent"
                    border.width: Theme.currentRingWidth
                    border.color: Theme.focusRingColor
                    opacity: recentSlot.focused ? 1 : 0

                    Behavior on opacity {
                        enabled: Theme.animationsEnabled
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.setActiveGame(recentSlot.modelData)
                    onClicked: {
                        root.recentIndex = recentSlot.index;
                        recentList.currentIndex = recentSlot.index;
                        root.gameOpened(recentSlot.modelData.id);
                    }
                }
            }
        }
    }
}
