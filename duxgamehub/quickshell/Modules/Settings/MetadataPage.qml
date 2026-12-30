pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Settings as DSettings
import qs.DCommon.Widgets
import qs.Services

// Unified Artwork & Metadata settings page with collapsible M3E provider sections,
// merge-safe credential loading, and a dedicated Missing Metadata sub-page.
DSettings.SettingsPage {
    id: root

    property bool keysLoaded: false
    property bool syncingSteam: false
    property string steamStatus: ""
    property bool checkingSgdbKey: false
    property string sgdbKeyFailure: ""
    property string sgdbKeyDraft: ""
    property string igdbClientId: ""
    property string igdbClientSecret: ""
    property string hltbCookie: ""
    property string rawgApiKey: ""
    property string ytCookies: ""
    property bool artworkFallback: true

    // Track saved state per provider so saved cards collapse into a green checkmark + Forget row.
    property bool igdbSaved: false
    property bool hltbSaved: false
    property bool steamKeySaved: false
    property bool rawgSaved: false
    property bool ytSaved: false

    property bool showingMissing: false
    property string missingFilter: ""

    readonly property var missingSections: {
        const defs = [
            { "key": "grid", "title": I18n.tr("Cover Art"), "fn": g => !g.art?.grid },
            { "key": "hero", "title": I18n.tr("Banner Art"), "fn": g => !g.art?.hero },
            { "key": "logo", "title": I18n.tr("Logo Art"), "fn": g => !g.art?.logo },
            { "key": "icon", "title": I18n.tr("Icon Art"), "fn": g => !g.art?.icon },
            { "key": "ach", "title": I18n.tr("Achievements"), "fn": g => !(g.achievementsTotal > 0) },
            { "key": "desc", "title": I18n.tr("Description"), "fn": g => !g.description },
            { "key": "dev", "title": I18n.tr("Developer"), "fn": g => !g.developer },
            { "key": "pub", "title": I18n.tr("Publisher"), "fn": g => !g.publisher },
            { "key": "genres", "title": I18n.tr("Genres"), "fn": g => !(g.genres?.length > 0) },
            { "key": "lang", "title": I18n.tr("Languages"), "fn": g => !(g.languages?.length > 0) },
            { "key": "rating", "title": I18n.tr("Rating"), "fn": g => !(g.rating > 0) },
            { "key": "age", "title": I18n.tr("Age Rating"), "fn": g => !g.ageRating },
            { "key": "hltb", "title": I18n.tr("HowLongToBeat"), "fn": g => !(g.hltbMain > 0) }
        ];
        const q = missingFilter.trim().toLowerCase();
        const real = Games.games.filter(g => g.nonGame !== true);
        return defs.map(d => {
            const list = real.filter(g => d.fn(g) && (q === "" || (g.name || "").toLowerCase().includes(q)));
            return { "key": d.key, "title": d.title, "count": list.length, "items": list.slice(0, 60) };
        });
    }

    readonly property int missingTotalGames: {
        let count = 0;
        for (const g of Games.games) {
            if (g.nonGame === true)
                continue;
            if (!g.art?.grid || !g.art?.hero || !g.art?.logo || !g.art?.icon || !g.description || !g.developer || !(g.rating > 0) || !(g.hltbMain > 0))
                count++;
        }
        return count;
    }

    component GroupedTextField: Rectangle {
        id: gtf
        property string text: ""
        property string placeholderText: ""
        property bool password: false
        property bool isError: false
        property bool solo: false
        signal textEdited(string nextText)
        signal accepted()

        readonly property real outerR: height / 2
        readonly property real innerR: Theme.groupedListInnerRadius ?? 4
        height: 38
        topLeftRadius: outerR
        bottomLeftRadius: outerR
        topRightRadius: solo ? outerR : innerR
        bottomRightRadius: solo ? outerR : innerR
        color: Theme.withAlpha(Theme.surfaceContainerHigh, gtfInput.activeFocus ? 0.95 : 0.72)
        border.width: gtfInput.activeFocus ? 2 : 1
        border.color: isError ? Theme.error : (gtfInput.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.55))

        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }
        Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

        TextInput {
            id: gtfInput
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            text: gtf.text
            echoMode: gtf.password ? TextInput.Password : TextInput.Normal
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            selectionColor: Theme.withAlpha(Theme.primary, 0.35)
            selectedTextColor: Theme.surfaceText
            onTextEdited: {
                gtf.text = text;
                gtf.textEdited(text);
            }
            onAccepted: gtf.accepted()
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 16
            anchors.rightMargin: 14
            visible: gtfInput.text === ""
            text: gtf.placeholderText
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
        }
    }

    component GroupedBtn: Rectangle {
        id: gbtn
        property bool isFirst: false
        property bool isLast: false
        property bool primary: false
        property bool enabledBtn: true
        property bool shown: true
        property string iconName: ""
        property string text: ""
        signal clicked

        readonly property real outerR: height / 2
        readonly property real innerR: Theme.groupedListInnerRadius ?? 4
        readonly property real targetW: gRow.implicitWidth + Theme.spacingL * 1.4
        width: shown ? targetW : 0
        height: 38
        opacity: shown ? (enabledBtn ? 1.0 : 0.55) : 0.0
        visible: width > 1
        clip: true
        topLeftRadius: (isFirst || gMouse.containsMouse) ? outerR : innerR
        bottomLeftRadius: (isFirst || gMouse.containsMouse) ? outerR : innerR
        topRightRadius: (isLast || gMouse.containsMouse) ? outerR : innerR
        bottomRightRadius: (isLast || gMouse.containsMouse) ? outerR : innerR
        color: !enabledBtn
            ? Theme.withAlpha(Theme.surfaceContainerHigh, 0.45)
            : primary
                ? (gMouse.containsMouse ? Qt.lighter(Theme.primary, 1.08) : Theme.primary)
                : (gMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.secondaryContainer)

        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }
        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

        Row {
            id: gRow
            anchors.centerIn: parent
            spacing: Theme.spacingXS
            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: gbtn.iconName !== ""
                name: gbtn.iconName
                size: 16
                color: gbtn.primary ? Theme.onPrimary : Theme.onSecondaryContainer
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: gbtn.text
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: gbtn.primary ? Theme.onPrimary : Theme.onSecondaryContainer
            }
        }

        MouseArea {
            id: gMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: gbtn.enabledBtn && gbtn.shown
            cursorShape: Qt.PointingHandCursor
            onClicked: gbtn.clicked()
        }
    }

    component AnimatedHint: StyledText {
        property string targetText: ""
        text: targetText
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap

        onTargetTextChanged: {
            if (!Theme.animationsEnabled)
                return;
            swapAnim.restart();
        }
        SequentialAnimation on opacity {
            id: swapAnim
            running: false
            NumberAnimation { to: 0.25; duration: 90 }
            NumberAnimation { to: 1.0; duration: 180; easing.type: Easing.OutCubic }
        }
    }

    function loadMetaKeys() {
        Backend.call("metadata.getKeys", {}, res => {
            if (!res || res.error)
                return;
            root.igdbClientId = res.igdbClientId || "";
            root.igdbClientSecret = res.igdbClientSecret || "";
            root.hltbCookie = res.hltbCookie || "";
            root.rawgApiKey = res.rawgApiKey || SettingsData.rawgApiKey || "";
            root.ytCookies = res.ytCookies || "";
            root.artworkFallback = res.artworkFallback !== false;
            if (!SettingsData.steamApiKey && res.steamApiKey)
                SettingsData.steamApiKey = res.steamApiKey;
            root.igdbSaved = root.igdbClientId.trim() !== "" && root.igdbClientSecret.trim() !== "";
            root.hltbSaved = root.hltbCookie.trim() !== "";
            root.steamKeySaved = (SettingsData.steamApiKey || "").trim() !== "";
            root.rawgSaved = root.rawgApiKey.trim() !== "";
            root.ytSaved = root.ytCookies.trim() !== "";
            root.keysLoaded = true;
        });
    }

    Component.onCompleted: loadMetaKeys()
    onVisibleChanged: if (visible) loadMetaKeys()

    Connections {
        target: Backend
        function onConnectedChanged() {
            if (Backend.connected)
                root.loadMetaKeys();
        }
    }

    function saveField(payload, andEnrich, onDone) {
        if (!root.keysLoaded) {
            ToastService.showError(I18n.tr("Still loading saved credentials — please try again"));
            return;
        }
        Backend.call("metadata.saveKeys", payload, res => {
            if (res && res.error) {
                ToastService.showError(res.error);
                return;
            }
            if (onDone)
                onDone();
            ToastService.showInfo(I18n.tr("Saved metadata credentials"));
            if (andEnrich) {
                Games.metadataRefreshStarted();
                Backend.call("games.enrichAll", {});
            }
        });
    }

    function saveSgdbKey(key) {
        checkingSgdbKey = true;
        sgdbKeyFailure = "";
        Backend.call("art.setKey", { "key": key }, result => {
            root.checkingSgdbKey = false;
            root.sgdbKeyFailure = result.error || "";
            if (result.error) {
                ToastService.showError(result.error);
                return;
            }
            if (key) {
                root.sgdbKeyDraft = "";
                ToastService.showInfo(I18n.tr("SteamGridDB key saved"));
            } else {
                ToastService.showInfo(I18n.tr("SteamGridDB key removed"));
            }
        });
    }

    function syncSteam() {
        if (syncingSteam)
            return;
        syncingSteam = true;
        steamStatus = I18n.tr("Syncing Steam library...");
        Backend.call("stores.sync", {
            "store": "steam",
            "steamApiKey": SettingsData.steamApiKey || "",
            "steamId64": SettingsData.steamId64 || ""
        }, res => {
            root.syncingSteam = false;
            if (res.error) {
                root.steamStatus = res.error;
                ToastService.showError(res.error);
                return;
            }
            root.steamStatus = I18n.tr("Synced — %1 added, %2 updated").arg(res.added || 0).arg(res.updated || 0);
            ToastService.showInfo(root.steamStatus);
        });
    }

    // --- Dedicated Missing Metadata Sub-Page ---
    DSettings.SettingsCard {
        visible: root.showingMissing
        title: I18n.tr("Missing metadata (%1 games)").arg(root.missingTotalGames)
        iconName: "manage_search"

        DSettings.SettingsRow {
            iconName: "arrow_back"
            title: I18n.tr("Back to Artwork & Metadata")
            clickable: true
            onClicked: root.showingMissing = false
        }

        DSettings.SettingsRow {
            iconName: "search"
            title: I18n.tr("Filter")

            DTextField {
                width: 260
                outlined: true
                text: root.missingFilter
                placeholderText: I18n.tr("Search game name…")
                onTextEdited: root.missingFilter = text
            }
        }
    }

    Repeater {
        model: root.showingMissing ? root.missingSections : []

        DCollapsibleSection {
            id: missSec
            required property var modelData
            width: parent.width
            showBackground: false
            visible: root.showingMissing && modelData.count > 0
            title: modelData.title + " (" + modelData.count + ")"
            expanded: false

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(missCol.implicitHeight, 320)
                contentHeight: missCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: missCol
                    width: parent.width
                    spacing: Theme.groupedListGap ?? 4

                    Repeater {
                        model: missSec.expanded ? missSec.modelData.items : []

                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === missSec.modelData.items.length - 1
                            readonly property real outerR: Theme.groupedListOuterRadius ?? 16
                            readonly property real innerR: Theme.groupedListInnerRadius ?? 4

                            width: missCol.width
                            height: 52
                            topLeftRadius: isFirst ? outerR : innerR
                            topRightRadius: isFirst ? outerR : innerR
                            bottomLeftRadius: isLast ? outerR : innerR
                            bottomRightRadius: isLast ? outerR : innerR
                            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.78)
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spacingM
                                anchors.rightMargin: Theme.spacingM
                                spacing: Theme.spacingM

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "sports_esports"
                                    size: 18
                                    color: Theme.surfaceVariantText
                                }

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(80, parent.width - 140)
                                    text: modelData.name
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight
                                }

                                DButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    variant: "tonal"
                                    buttonHeight: 30
                                    iconName: "refresh"
                                    text: I18n.tr("Refresh")
                                    onClicked: Games.refreshMetadata(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- 0. General (always visible when not on Missing sub-page) ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("General")
        iconName: "tune"

        DSettings.SettingsRow {
            iconName: "auto_fix_high"
            title: I18n.tr("Auto-fallback for all metadata & artwork")
            subtitle: root.artworkFallback
                ? I18n.tr("Enabled — missing descriptions, developers, publishers, languages, ratings, age ratings & artwork automatically use fallback sources.")
                : I18n.tr("Disabled — only each game's primary store source is queried.")

            DToggle {
                checked: root.artworkFallback
                onToggled: on => {
                    root.artworkFallback = on;
                    root.saveField({ "artworkFallback": on }, false);
                }
            }
        }

        DSettings.SettingsRow {
            iconName: "manage_search"
            title: I18n.tr("Missing metadata (%1)").arg(root.missingTotalGames)
            subtitle: I18n.tr("Inspect real games still missing artwork, descriptions, developers, ratings, or HLTB times")
            clickable: true
            showChevron: true
            onClicked: {
                root.missingFilter = "";
                root.showingMissing = true;
            }
        }
    }

    // --- 1. SteamGridDB ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: "SteamGridDB"
        iconName: "image"

        DSettings.SettingsRow {
            iconName: Artwork.hasKey ? "check_circle" : "key"
            iconColor: Artwork.hasKey ? Theme.success : Theme.surfaceVariantText
            title: Artwork.hasKey ? I18n.tr("API key saved") : I18n.tr("SteamGridDB API key")

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: Artwork.hasKey
                variant: "tonal"
                iconName: "delete"
                text: I18n.tr("Forget")
                enabled: !root.checkingSgdbKey
                onClicked: root.saveSgdbKey("")
            }

            body: Item {
                width: parent.width
                height: !Artwork.hasKey ? sgdbCol.implicitHeight : 0
                opacity: !Artwork.hasKey ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: sgdbCol
                    width: parent.width
                    spacing: Theme.spacingXS

                Row {
                    width: parent.width
                    spacing: Theme.groupedListGap ?? 4

                    GroupedTextField {
                        width: Math.max(160, parent.width - sgdbBtns.width - parent.spacing)
                        password: true
                        text: root.sgdbKeyDraft
                        placeholderText: I18n.tr("Paste SteamGridDB API key")
                        isError: root.sgdbKeyFailure !== ""
                        onTextEdited: nextText => root.sgdbKeyDraft = nextText
                        onAccepted: root.saveSgdbKey(root.sgdbKeyDraft.trim())
                    }

                    Row {
                        id: sgdbBtns
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.sgdbKeyDraft.trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                        GroupedBtn {
                            isFirst: false
                            isLast: false
                            shown: root.sgdbKeyDraft.trim() === ""
                            iconName: "open_in_new"
                            text: I18n.tr("Get key")
                            onClicked: Qt.openUrlExternally("https://www.steamgriddb.com/profile/preferences/api")
                        }
                        GroupedBtn {
                            isFirst: false
                            isLast: true
                            primary: true
                            enabledBtn: root.sgdbKeyDraft.trim() !== "" && !root.checkingSgdbKey
                            iconName: "save"
                            text: root.checkingSgdbKey ? I18n.tr("Checking…") : I18n.tr("Save")
                            onClicked: root.saveSgdbKey(root.sgdbKeyDraft.trim())
                        }
                    }
                }

                AnimatedHint {
                    width: parent.width
                    targetText: root.sgdbKeyDraft.trim() === ""
                        ? I18n.tr("Click Get key → sign in to steamgriddb.com → copy your API key and paste it above.")
                        : I18n.tr("Key entered — click Save to validate and apply.")
                }
                }
            }
        }
    }

    // --- 2. IGDB (Free Official API) ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("IGDB Ratings & Fallback Metadata")
        iconName: "timer"

        DSettings.SettingsRow {
            iconName: root.igdbSaved ? "check_circle" : "key"
            iconColor: root.igdbSaved ? Theme.success : Theme.surfaceVariantText
            title: root.igdbSaved ? I18n.tr("IGDB credentials saved") : I18n.tr("Twitch Client ID & Secret")

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.igdbSaved
                variant: "tonal"
                iconName: "delete"
                text: I18n.tr("Forget")
                onClicked: {
                    root.igdbClientId = "";
                    root.igdbClientSecret = "";
                    root.igdbSaved = false;
                    root.saveField({ "igdbClientId": "", "igdbClientSecret": "" }, false);
                }
            }

            body: Item {
                width: parent.width
                height: !root.igdbSaved ? igdbCol.implicitHeight : 0
                opacity: !root.igdbSaved ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: igdbCol
                    width: parent.width
                    spacing: Theme.spacingS

                    GroupedTextField {
                        width: parent.width
                        solo: true
                        text: root.igdbClientId
                        placeholderText: I18n.tr("IGDB / Twitch Client ID")
                        onTextEdited: nextText => root.igdbClientId = nextText
                    }

                    Row {
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 4

                        GroupedTextField {
                            width: Math.max(160, parent.width - igdbBtns.width - parent.spacing)
                            text: root.igdbClientSecret
                            password: true
                            placeholderText: I18n.tr("IGDB / Twitch Client Secret")
                            onTextEdited: nextText => root.igdbClientSecret = nextText
                        }

                        Row {
                            id: igdbBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.igdbClientSecret.trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                            GroupedBtn {
                                isFirst: false
                                isLast: false
                                shown: root.igdbClientSecret.trim() === ""
                                iconName: "open_in_new"
                                text: I18n.tr("Twitch Portal")
                                onClicked: Qt.openUrlExternally("https://dev.twitch.tv/console/apps")
                            }
                            GroupedBtn {
                                isFirst: false
                                isLast: true
                                primary: true
                                iconName: "save"
                                text: I18n.tr("Save & Enrich")
                                onClicked: root.saveField({
                                    "igdbClientId": root.igdbClientId.trim(),
                                    "igdbClientSecret": root.igdbClientSecret.trim()
                                }, true, () => {
                                    root.igdbSaved = root.igdbClientId.trim() !== "" && root.igdbClientSecret.trim() !== "";
                                })
                            }
                        }
                    }

                    AnimatedHint {
                        width: parent.width
                        targetText: (root.igdbClientId.trim() === "" || root.igdbClientSecret.trim() === "")
                            ? I18n.tr("Open Twitch Portal → Register App → OAuth Redirect URL: http://localhost, Category: Other → paste Client ID & Secret.")
                            : I18n.tr("Credentials entered — click Save & Enrich to fetch ratings, age ratings, devs, publishers & languages.")
                    }
                }
            }
        }
    }

    // --- 3. HowLongToBeat ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("HowLongToBeat")
        iconName: "hourglass_bottom"

        DSettings.SettingsRow {
            iconName: root.hltbSaved ? "check_circle" : "cookie"
            iconColor: root.hltbSaved ? Theme.success : Theme.surfaceVariantText
            title: root.hltbSaved ? I18n.tr("Browser cookie saved") : I18n.tr("Browser Cookie")

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.hltbSaved
                variant: "tonal"
                iconName: "delete"
                text: I18n.tr("Forget")
                onClicked: {
                    root.hltbCookie = "";
                    root.hltbSaved = false;
                    root.saveField({ "hltbCookie": "" }, false);
                }
            }

            body: Item {
                width: parent.width
                height: !root.hltbSaved ? hltbCol.implicitHeight : 0
                opacity: !root.hltbSaved ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: hltbCol
                    width: parent.width
                    spacing: Theme.spacingXS

                    Row {
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 4

                        GroupedTextField {
                            width: Math.max(160, parent.width - hltbBtns.width - parent.spacing)
                            text: root.hltbCookie
                            password: true
                            placeholderText: I18n.tr("Optional Cookie header")
                            onTextEdited: nextText => root.hltbCookie = nextText
                        }

                        Row {
                            id: hltbBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.hltbCookie.trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                            GroupedBtn {
                                isFirst: false
                                isLast: false
                                shown: root.hltbCookie.trim() === ""
                                iconName: "open_in_new"
                                text: I18n.tr("Open HLTB")
                                onClicked: Qt.openUrlExternally("https://howlongtobeat.com/")
                            }
                            GroupedBtn {
                                isFirst: false
                                isLast: true
                                primary: true
                                iconName: "save"
                                text: I18n.tr("Save")
                                onClicked: root.saveField({ "hltbCookie": root.hltbCookie.trim() }, false, () => {
                                    root.hltbSaved = root.hltbCookie.trim() !== "";
                                })
                            }
                        }
                    }

                    AnimatedHint {
                        width: parent.width
                        targetText: root.hltbCookie.trim() === ""
                            ? I18n.tr("Open HLTB in your browser → F12 → Network → click init?t=... → Request Headers → copy Cookie value and paste here.")
                            : I18n.tr("Cookie entered — click Save to enable HLTB Main / Extra / Completionist times.")
                    }
                }
            }
        }
    }

    // --- 4. Steam Web API & Achievements ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("Steam Web API & Achievements")
        iconName: "sports_esports"

        DSettings.SettingsRow {
            iconName: root.steamKeySaved ? "check_circle" : "key"
            iconColor: root.steamKeySaved ? Theme.success : Theme.surfaceVariantText
            title: root.steamKeySaved ? I18n.tr("API key saved") : I18n.tr("Steam Web API Key (Optional)")

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.steamKeySaved
                spacing: Theme.groupedListGap ?? 4

                GroupedBtn {
                    isFirst: true
                    iconName: root.syncingSteam ? "hourglass_empty" : "sync"
                    enabledBtn: !root.syncingSteam
                    text: root.syncingSteam ? I18n.tr("Syncing…") : I18n.tr("Sync")
                    onClicked: root.syncSteam()
                }
                GroupedBtn {
                    isLast: true
                    iconName: "delete"
                    text: I18n.tr("Forget")
                    onClicked: {
                        SettingsData.steamApiKey = "";
                        root.steamKeySaved = false;
                        root.saveField({ "steamApiKey": "" }, false);
                    }
                }
            }

            body: Item {
                width: parent.width
                height: !root.steamKeySaved ? steamCol.implicitHeight : 0
                opacity: !root.steamKeySaved ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: steamCol
                    width: parent.width
                    spacing: Theme.spacingXS

                    Row {
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 4

                        GroupedTextField {
                            width: Math.max(160, parent.width - steamBtns.width - parent.spacing)
                            text: SettingsData.steamApiKey
                            password: true
                            placeholderText: I18n.tr("32-character Steam Web API key")
                            onTextEdited: nextText => SettingsData.steamApiKey = nextText
                        }

                        Row {
                            id: steamBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: (SettingsData.steamApiKey || "").trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                            GroupedBtn {
                                isFirst: false
                                isLast: false
                                shown: (SettingsData.steamApiKey || "").trim() === ""
                                iconName: "open_in_new"
                                text: I18n.tr("Get key")
                                onClicked: Qt.openUrlExternally("https://steamcommunity.com/dev/apikey")
                            }
                            GroupedBtn {
                                isFirst: false
                                isLast: true
                                primary: true
                                enabledBtn: (SettingsData.steamApiKey || "").trim() !== ""
                                iconName: "save"
                                text: I18n.tr("Save")
                                onClicked: root.saveField({ "steamApiKey": (SettingsData.steamApiKey || "").trim() }, false, () => {
                                    root.steamKeySaved = (SettingsData.steamApiKey || "").trim() !== "";
                                })
                            }
                        }
                    }

                    AnimatedHint {
                        width: parent.width
                        targetText: (SettingsData.steamApiKey || "").trim() === ""
                            ? I18n.tr("Click Get key → register any domain name (e.g. localhost) → paste your key. SteamID64 is auto-detected.")
                            : I18n.tr("Key entered — click Save to enable online Steam library and unlocked achievements.")
                    }
                }
            }
        }
    }

    // --- 5. RAWG & PSN Metadata ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("RAWG & PSN Metadata")
        iconName: "auto_awesome"

        DSettings.SettingsRow {
            iconName: root.rawgSaved ? "check_circle" : "key"
            iconColor: root.rawgSaved ? Theme.success : Theme.surfaceVariantText
            title: root.rawgSaved ? I18n.tr("RAWG API key saved") : I18n.tr("RAWG API Key (Optional)")

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.rawgSaved
                variant: "tonal"
                iconName: "delete"
                text: I18n.tr("Forget")
                onClicked: {
                    root.rawgApiKey = "";
                    SettingsData.rawgApiKey = "";
                    root.rawgSaved = false;
                    root.saveField({ "rawgApiKey": "" }, false);
                }
            }

            body: Item {
                width: parent.width
                height: !root.rawgSaved ? rawgCol.implicitHeight : 0
                opacity: !root.rawgSaved ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: rawgCol
                    width: parent.width
                    spacing: Theme.spacingXS

                    Row {
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 4

                        GroupedTextField {
                            width: Math.max(160, parent.width - rawgBtns.width - parent.spacing)
                            text: root.rawgApiKey
                            password: true
                            placeholderText: I18n.tr("Paste RAWG.io API key")
                            onTextEdited: nextText => root.rawgApiKey = nextText
                        }

                        Row {
                            id: rawgBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.rawgApiKey.trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                            GroupedBtn {
                                isFirst: false
                                isLast: false
                                shown: root.rawgApiKey.trim() === ""
                                iconName: "open_in_new"
                                text: I18n.tr("Get key")
                                onClicked: Qt.openUrlExternally("https://rawg.io/apidocs")
                            }
                            GroupedBtn {
                                isFirst: false
                                isLast: true
                                primary: true
                                iconName: "save"
                                text: I18n.tr("Save & Enrich")
                                onClicked: {
                                    SettingsData.rawgApiKey = root.rawgApiKey.trim();
                                    root.saveField({ "rawgApiKey": root.rawgApiKey.trim() }, true, () => {
                                        root.rawgSaved = root.rawgApiKey.trim() !== "";
                                    });
                                }
                            }
                        }
                    }

                    AnimatedHint {
                        width: parent.width
                        targetText: root.rawgApiKey.trim() === ""
                            ? I18n.tr("Click Get key → create a free account at rawg.io/apidocs → paste key for Metacritic ratings, ESRB age ratings, dates & genres.")
                            : I18n.tr("RAWG key entered — click Save & Enrich to fill missing ratings, age ratings, dates & genres.")
                    }
                }
            }
        }
    }

    // --- 6. Game Tunes (YouTube Cookies) ---
    DSettings.SettingsCard {
        visible: !root.showingMissing
        title: I18n.tr("Game Tunes (YouTube Cookies)")
        iconName: "music_note"

        DSettings.SettingsRow {
            iconName: root.ytSaved ? "check_circle" : "cookie"
            iconColor: root.ytSaved ? Theme.success : Theme.surfaceVariantText
            title: root.ytSaved ? I18n.tr("YouTube cookies saved") : I18n.tr("Browser name or cookies.txt path")

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.ytSaved
                variant: "tonal"
                iconName: "delete"
                text: I18n.tr("Forget")
                onClicked: {
                    root.ytCookies = "";
                    root.ytSaved = false;
                    root.saveField({ "ytCookies": "" }, false);
                }
            }

            body: Item {
                width: parent.width
                height: !root.ytSaved ? ytCol.implicitHeight : 0
                opacity: !root.ytSaved ? 1 : 0
                clip: true
                Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                Column {
                    id: ytCol
                    width: parent.width
                    spacing: Theme.spacingXS

                    Row {
                        width: parent.width
                        spacing: Theme.groupedListGap ?? 4

                        GroupedTextField {
                            width: Math.max(160, parent.width - ytBtns.width - parent.spacing)
                            text: root.ytCookies
                            placeholderText: I18n.tr("e.g. firefox, chrome, or /path/to/cookies.txt")
                            onTextEdited: nextText => root.ytCookies = nextText
                        }

                        Row {
                            id: ytBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.ytCookies.trim() === "" ? (Theme.groupedListGap ?? 4) : 0

                            GroupedBtn {
                                isFirst: false
                                isLast: false
                                shown: root.ytCookies.trim() === ""
                                iconName: "open_in_new"
                                text: I18n.tr("Open YouTube")
                                onClicked: Qt.openUrlExternally("https://www.youtube.com/")
                            }
                            GroupedBtn {
                                isFirst: false
                                isLast: true
                                primary: true
                                iconName: "save"
                                text: I18n.tr("Save & Fetch")
                                onClicked: root.saveField({ "ytCookies": root.ytCookies.trim() }, true, () => {
                                    root.ytSaved = root.ytCookies.trim() !== "";
                                })
                            }
                        }
                    }

                    AnimatedHint {
                        width: parent.width
                        targetText: root.ytCookies.trim() === ""
                            ? I18n.tr("Enter your signed-in browser name (firefox, chrome, brave) or a Netscape cookies.txt file path.")
                            : I18n.tr("Cookies entered — click Save & Fetch to download soundtracks with yt-dlp.")
                    }
                }
            }
        }
    }
}
