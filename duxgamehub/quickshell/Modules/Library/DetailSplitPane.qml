pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// Rich Solaris right-side split-view detail panel (SS1 for List view, SS2 for Covers/Banners/Icons).
Rectangle {
    id: root

    property var game: null
    property var held: null
    property var requestedDetails: ({})
    property var mediaItems: []
    property int mediaIndex: 0
    property string _mediaFetchedForId: ""

    readonly property bool windows: Games.isWindows(held)
    readonly property bool ownGame: !!held && !held.launcher
    readonly property bool isWide: width >= 580
    readonly property bool hasHLTB: (held?.hltbMain ?? 0) > 0 || (held?.hltbExtra ?? 0) > 0 || (held?.hltbComplete ?? 0) > 0
    readonly property string sizeText: held ? Games.sizeLabel(held) : ""
    readonly property var curMedia: mediaItems[mediaIndex] ?? null

    signal closeRequested
    signal editRequested(var game)
    signal savesRequested(var game)
    signal fullDetailsRequested(string id)
    signal menuRequested(var game, Item from)

    function fmtHours(h) {
        if (!h || h <= 0) return "";
        const totalMin = Math.round(h * 60);
        const hrs = Math.floor(totalMin / 60);
        const mins = totalMin % 60;
        if (hrs === 0) return mins + "m";
        if (mins === 0) return hrs + "h";
        return hrs + "h " + mins + "m";
    }

    function stepMedia(delta) {
        const n = mediaItems.length;
        if (n <= 1) return;
        mediaIndex = (mediaIndex + delta + n) % n;
        SoundService.playNav();
    }

    function loadMedia(g) {
        const gid = g?.id ?? "";
        if (gid === _mediaFetchedForId) return;
        _mediaFetchedForId = gid;
        mediaIndex = 0;
        const hero = g?.art?.hero ?? "";
        mediaItems = hero ? [{ "type": "image", "title": I18n.tr("Artwork"), "thumb": hero, "url": hero, "local": true }] : [];
        if (!gid) return;
        Backend.call("games.media", { "id": gid }, res => {
            if (root.held?.id !== gid) return;
            if (res && !res.error && res.items && res.items.length > 0)
                root.mediaItems = res.items;
        });
    }

    readonly property var detailRows: {
        const g = held;
        if (!g) return [];
        const rows = [];
        const last = Games.lastPlayed(g);
        if (last) rows.push({ "icon": "history", "label": I18n.tr("Recent Activity"), "value": last });
        if (g.added > 0) rows.push({ "icon": "calendar_today", "label": I18n.tr("Date Added"), "value": Games.dateTime(new Date(g.added * 1000).toISOString()) });
        if (g.dir) rows.push({ "icon": "folder", "label": I18n.tr("Install Folder"), "value": Paths.shortenHome(g.dir) });
        if (sizeText !== "") rows.push({ "icon": "storage", "label": g.gone ? I18n.tr("Required Size") : I18n.tr("Install Size"), "value": sizeText });
        if (g.releaseDate) rows.push({ "icon": "event", "label": I18n.tr("Release Date"), "value": g.releaseDate });
        if (g.launcher) rows.push({ "icon": "storefront", "label": I18n.tr("Library"), "value": Games.launcherName(g) });
        rows.push({ "icon": "devices", "label": I18n.tr("Platform"), "value": windows ? (g.launcher ? I18n.tr("Windows") : I18n.tr("Windows (%1)").arg(Runners.nameFor(g))) : I18n.tr("Linux") });
        if (g.developer) rows.push({ "icon": "code", "label": I18n.tr("Developer"), "value": g.developer });
        if (g.publisher) rows.push({ "icon": "business", "label": I18n.tr("Publisher"), "value": g.publisher });
        if ((g.genres?.length ?? 0) > 0) rows.push({ "icon": "category", "label": I18n.tr("Genres"), "value": g.genres.join(" • ") });
        if ((g.collections?.length ?? 0) > 0) rows.push({ "icon": "collections_bookmark", "label": I18n.tr("Collections"), "value": g.collections.join(", ") });
        if (g.rating > 0) rows.push({ "icon": "star", "label": I18n.tr("Rating"), "value": g.rating + " / 100" });
        if (g.achievementsTotal > 0) rows.push({ "icon": "emoji_events", "label": I18n.tr("Achievements"), "value": (g.achievementsUnlocked > 0 ? (g.achievementsUnlocked + " / ") : "") + g.achievementsTotal });
        if ((g.languages?.length ?? 0) > 0) rows.push({ "icon": "translate", "label": I18n.tr("Languages"), "value": g.languages.slice(0, 5).join(", ") + (g.languages.length > 5 ? " +" + (g.languages.length - 5) : "") });
        return rows;
    }

    onGameChanged: {
        if (!game)
            return;
        held = game;
        loadMedia(game);
        if (typeof game.launcher === "string" && game.launcher.startsWith("steam:")) {
            const missing = !game.description || !(game.art && game.art.grid && game.art.hero);
            if (missing && !requestedDetails[game.id]) {
                const next = Object.assign({}, requestedDetails);
                next[game.id] = true;
                requestedDetails = next;
                Backend.call("games.fetchDetails", { "id": game.id }, null);
            }
        }
    }

    onWindowsChanged: {
        if (windows)
            Runners.refresh();
    }

    color: Theme.withAlpha(Theme.surfaceContainerLow, Math.min(0.92, Math.max(0.76, Theme.floatingWindowTransparency)))
    radius: Theme.groupedListOuterRadius ?? 16
    border.width: 1
    border.color: Theme.outlineMedium ?? Theme.outlineVariant
    clip: true

    readonly property string about: {
        if (!held) return "";
        const parts = [];
        if (held.launcher) parts.push(Games.launcherName(held));
        if (!held.launcher || windows) parts.push(windows ? I18n.tr("Windows") : I18n.tr("Linux"));
        else if (windows) parts.push(Runners.nameFor(held));
        return parts.join(" · ");
    }

    DFlickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + Theme.spacingXL
        clip: true

        Column {
            id: contentCol
            width: parent.width
            spacing: Theme.spacingM

            // HERO BANNER HEADER (cover + logo + title + close button)
            Item {
                width: parent.width
                height: Math.min(280, Math.max(190, Math.round(width * 0.42)))
                clip: true

                GameArt {
                    anchors.fill: parent
                    game: root.held
                    kind: (root.held?.art?.hero) ? "hero" : "grid"
                }

                // Smooth fade scrim into panel surface
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.withAlpha(Theme.hostSurface, 0.12) }
                        GradientStop { position: 0.55; color: Theme.withAlpha(root.color, 0.48) }
                        GradientStop { position: 1.0; color: root.color }
                    }
                }

                // Optional game logo centered-right like SS1/SS2
                CachingImage {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingXL
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -Theme.spacingM
                    width: Math.min(parent.width * 0.46, 320)
                    height: Math.min(parent.height * 0.52, 140)
                    imagePath: root.held?.art?.logo ?? ""
                    maxCacheSize: 512
                    cacheVariant: "logo"
                    animate: false
                    fillMode: Image.PreserveAspectFit
                    visible: status === Image.Ready && (root.held?.art?.hero ?? "") !== ""
                    opacity: 0.92
                }

                // Close button (top-right)
                DActionButton {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theme.spacingS
                    buttonSize: Theme.buttonHeightXS
                    iconName: "close"
                    iconColor: Theme.surfaceText
                    backgroundColor: Theme.withAlpha(Theme.hostSurface, 0.72)
                    tooltipText: I18n.tr("Close details (F9)")
                    onClicked: root.closeRequested()
                }

                // Overlapping poster + title + platform badge
                Row {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Theme.spacingL
                    anchors.rightMargin: Theme.spacingL
                    anchors.bottomMargin: Theme.spacingS
                    spacing: Theme.spacingM

                    ClippingRectangle {
                        width: root.isWide ? 96 : 74
                        height: Math.round(width * 1.5)
                        radius: Theme.cornerRadiusM
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.65)

                        GameArt {
                            anchors.fill: parent
                            game: root.held
                            kind: "grid"
                        }
                    }

                    Column {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.spacingXXS
                        width: parent.width - (root.isWide ? 96 : 74) - Theme.spacingM
                        spacing: Theme.spacingXS

                        StyledText {
                            width: parent.width
                            text: root.held?.name ?? ""
                            font.pixelSize: root.isWide ? Theme.fontSizeXXLarge : Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: Theme.spacingS

                            PlatformLogo {
                                anchors.verticalCenter: parent.verticalCenter
                                game: root.held
                                size: 16
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.about
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }

                            Rectangle {
                                visible: (root.held?.rating ?? 0) > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: ratingLbl.implicitWidth + 12
                                height: 20
                                radius: 10
                                color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                                StyledText {
                                    id: ratingLbl
                                    anchors.centerIn: parent
                                    text: "★ " + (root.held?.rating ?? 0)
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: Theme.primary
                                }
                            }
                        }
                    }
                }
            }

            // ACTION BUTTON ROW (Play | More | Edit | Fav | Saves | Menu)
            Row {
                width: parent.width - Theme.spacingL * 2
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingS

                PlayButton {
                    width: Math.max(132, Math.min(180, parent.width * 0.34))
                    focusPolicy: Qt.TabFocus
                    game: root.held
                }

                DButton {
                    text: I18n.tr("More")
                    iconName: "open_in_full"
                    variant: "tonal"
                    onClicked: if (root.held) root.fullDetailsRequested(root.held.id)
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.groupedListGap ?? 4

                    readonly property real outerR: height / 2
                    readonly property real innerR: 6

                    Rectangle {
                        width: 38; height: 38
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        color: editMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        DIcon { anchors.centerIn: parent; name: "edit"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("Edit (F2)") }
                        MouseArea { id: editMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.editRequested(root.held) }
                    }

                    Rectangle {
                        width: 38; height: 38
                        topLeftRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        color: root.held?.favorite ? Theme.withAlpha(Theme.primary, 0.22) : (favMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        DIcon { anchors.centerIn: parent; name: "favorite"; filled: root.held?.favorite === true; size: 18; color: root.held?.favorite ? Theme.primary : Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: root.held?.favorite ? I18n.tr("Remove from favorites") : I18n.tr("Add to favorites") }
                        MouseArea { id: favMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) Games.setFavorite(root.held, !root.held.favorite) }
                    }

                    Rectangle {
                        visible: root.ownGame
                        width: 38; height: 38
                        topLeftRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        color: savesMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        DIcon { anchors.centerIn: parent; name: "save"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("Saves") }
                        MouseArea { id: savesMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.savesRequested(root.held) }
                    }

                    Rectangle {
                        id: moreBtn
                        width: 38; height: 38
                        topLeftRadius: moreMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: moreMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        color: moreMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        DIcon { anchors.centerIn: parent; name: "more_vert"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("More") }
                        MouseArea { id: moreMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.menuRequested(root.held, moreBtn) }
                    }
                }
            }

            // HORIZONTAL STATS STRIP (Last Played | Time Played | Size | HowLongToBeat)
            Rectangle {
                width: parent.width - Theme.spacingL * 2
                anchors.horizontalCenter: parent.horizontalCenter
                height: statsBarFlow.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadiusL
                color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
                border.width: 1
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                Flow {
                    id: statsBarFlow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingL

                    // Last Played
                    Row {
                        spacing: Theme.spacingS
                        DIcon { anchors.verticalCenter: parent.verticalCenter; name: "calendar_today"; size: 18; color: Theme.primary }
                        Column {
                            spacing: 1
                            StyledText { text: I18n.tr("Last Played"); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                            StyledText { text: root.held ? (Games.lastPlayed(root.held) || I18n.tr("Never")) : "—"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText }
                        }
                    }

                    // Time Played
                    Row {
                        spacing: Theme.spacingS
                        DIcon { anchors.verticalCenter: parent.verticalCenter; name: "schedule"; size: 18; color: Theme.primary }
                        Column {
                            spacing: 1
                            StyledText { text: I18n.tr("Time Played"); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                            StyledText { text: root.held ? (Games.playtime(root.held) || I18n.tr("Not Played")) : "—"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText }
                        }
                    }

                    // Disk / Required Size
                    Row {
                        visible: root.sizeText !== ""
                        spacing: Theme.spacingS
                        DIcon { anchors.verticalCenter: parent.verticalCenter; name: "storage"; size: 18; color: Theme.primary }
                        Column {
                            spacing: 1
                            StyledText { text: root.held?.gone ? I18n.tr("Required Size") : I18n.tr("Disk Size"); font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                            StyledText { text: root.sizeText; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText }
                        }
                    }

                    // HowLongToBeat pill strip
                    Row {
                        visible: root.hasHLTB
                        spacing: Theme.spacingS

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18
                            visible: hltbLogo.status === Image.Ready

                            Image {
                                id: hltbLogo
                                anchors.fill: parent
                                source: Qt.resolvedUrl("../../Assets/logos/hltb.png")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }
                            MultiEffect {
                                anchors.fill: hltbLogo
                                source: hltbLogo
                                colorization: 1.0
                                colorizationColor: Theme.primary
                            }
                        }

                        Column {
                            spacing: 3
                            StyledText { text: "HowLongToBeat"; font.pixelSize: Theme.fontSizeSmall - 1; color: Theme.surfaceVariantText }
                            Row {
                                spacing: Theme.spacingXS
                                Repeater {
                                    model: [
                                        ...(root.held?.hltbMain > 0 ? [{ "val": root.fmtHours(root.held.hltbMain), "col": "#59a9ff" }] : []),
                                        ...(root.held?.hltbExtra > 0 ? [{ "val": root.fmtHours(root.held.hltbExtra), "col": "#58d68d" }] : []),
                                        ...(root.held?.hltbComplete > 0 ? [{ "val": root.fmtHours(root.held.hltbComplete), "col": "#f16d6d" }] : [])
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        width: hbTxt.implicitWidth + 12
                                        height: 20
                                        radius: 10
                                        color: Theme.withAlpha(modelData.col, 0.22)
                                        border.width: 1
                                        border.color: Theme.withAlpha(modelData.col, 0.55)
                                        StyledText {
                                            id: hbTxt
                                            anchors.centerIn: parent
                                            text: parent.modelData.val
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: Theme.surfaceText
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 2-COLUMN DETAILS + MEDIA SECTION (side-by-side when wide like SS1/SS2, stacked when narrow)
            Grid {
                width: parent.width - Theme.spacingL * 2
                anchors.horizontalCenter: parent.horizontalCenter
                columns: root.isWide ? 2 : 1
                spacing: Theme.spacingM

                // LEFT CARD: Details table
                Rectangle {
                    id: detailsCard
                    width: root.isWide ? Math.floor((parent.width - Theme.spacingM) * 0.46) : parent.width
                    height: detailsInner.implicitHeight + Theme.spacingL * 2
                    radius: Theme.cornerRadiusL
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Column {
                        id: detailsInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingS

                        StyledText {
                            text: I18n.tr("Details")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.primary
                        }

                        Rectangle {
                            width: 48
                            height: 2
                            radius: 1
                            color: Theme.primary
                        }

                        Repeater {
                            model: root.detailRows

                            Row {
                                required property var modelData
                                width: detailsInner.width
                                spacing: Theme.spacingS

                                DIcon {
                                    anchors.top: parent.top
                                    anchors.topMargin: 2
                                    name: modelData.icon
                                    size: 16
                                    color: Theme.surfaceVariantText
                                }

                                StyledText {
                                    width: Math.min(118, detailsInner.width * 0.42)
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    width: detailsInner.width - 16 - Theme.spacingS * 2 - Math.min(118, detailsInner.width * 0.42)
                                    text: modelData.value
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                }

                // RIGHT CARD: Media / Screenshots viewer
                Rectangle {
                    id: mediaCard
                    width: root.isWide ? (parent.width - detailsCard.width - Theme.spacingM) : parent.width
                    height: Math.max(detailsCard.height, mediaInner.implicitHeight + Theme.spacingL * 2)
                    radius: Theme.cornerRadiusL
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                    Column {
                        id: mediaInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingS

                        Row {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                text: root.curMedia?.type === "video" ? I18n.tr("Video") : I18n.tr("Screenshots")
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                                color: Theme.primary
                            }

                            StyledText {
                                visible: root.mediaItems.length > 1
                                anchors.verticalCenter: parent.verticalCenter
                                text: (root.mediaIndex + 1) + " / " + root.mediaItems.length
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }

                        ClippingRectangle {
                            width: parent.width
                            height: Math.max(150, Math.round(width * 0.5625))
                            radius: Theme.cornerRadiusM
                            color: Theme.surfaceContainerHighest

                            Image {
                                anchors.fill: parent
                                source: {
                                    const it = root.curMedia;
                                    if (!it) return "";
                                    if (it.local) return Paths.fileUrl(it.url);
                                    return it.type === "video" ? (it.thumb || "") : (it.url || it.thumb || "");
                                }
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                visible: root.curMedia?.type === "video"
                                width: 48; height: 48; radius: 24
                                color: Theme.withAlpha("#000000", 0.62)
                                DIcon { anchors.centerIn: parent; name: "play_arrow"; filled: true; size: 28; color: "#ffffff" }
                            }

                            // Prev / Next buttons when multiple media items
                            DActionButton {
                                visible: root.mediaItems.length > 1
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.spacingXS
                                anchors.verticalCenter: parent.verticalCenter
                                buttonSize: Theme.buttonHeightXS
                                iconName: "chevron_left"
                                iconColor: "#ffffff"
                                backgroundColor: Theme.withAlpha("#000000", 0.52)
                                onClicked: root.stepMedia(-1)
                            }
                            DActionButton {
                                visible: root.mediaItems.length > 1
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.spacingXS
                                anchors.verticalCenter: parent.verticalCenter
                                buttonSize: Theme.buttonHeightXS
                                iconName: "chevron_right"
                                iconColor: "#ffffff"
                                backgroundColor: Theme.withAlpha("#000000", 0.52)
                                onClicked: root.stepMedia(1)
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.held) root.fullDetailsRequested(root.held.id)
                            }
                        }
                    }
                }
            }

            // GENRE CHIPS
            Flow {
                visible: (root.held?.genres?.length ?? 0) > 0
                width: parent.width - Theme.spacingL * 2
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingXS

                Repeater {
                    model: root.held?.genres ?? []

                    Rectangle {
                        required property string modelData
                        width: genreTxt.implicitWidth + Theme.spacingM * 1.4
                        height: 26
                        radius: 13
                        color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                        StyledText {
                            id: genreTxt
                            anchors.centerIn: parent
                            text: parent.modelData
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.primary
                        }
                    }
                }
            }

            // DESCRIPTION CARD
            Rectangle {
                visible: !!root.held?.description
                width: parent.width - Theme.spacingL * 2
                anchors.horizontalCenter: parent.horizontalCenter
                height: descText.implicitHeight + Theme.spacingL * 2
                radius: Theme.cornerRadiusL
                color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
                border.width: 1
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                StyledText {
                    id: descText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.spacingL
                    text: root.held?.description ?? ""
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                    lineHeight: 1.3
                }
            }
        }
    }
}
