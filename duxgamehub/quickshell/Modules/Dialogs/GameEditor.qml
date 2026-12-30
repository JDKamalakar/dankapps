import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets
import qs.DCommon.Settings

OverlayDialog {
    id: root

    property var game: ({})
    property string failure: ""
    readonly property bool isNew: !game.id
    // Another launcher starts this one, with its own settings.
    readonly property string launcher: game.launcher || ""
    readonly property string launcherKind: launcher.split(":")[0]
    readonly property bool externalLauncher: ["steam", "lutris", "heroic"].includes(launcherKind)
    readonly property bool windows: Games.isWindows(game) && !externalLauncher
    property bool useFixes: true
    property bool steamRuntime: false
    property bool useDXVK: true
    property var envDraft: ({})

    function envFlag(key, fallback) {
        const v = envDraft[key];
        return v !== undefined ? String(v) : (fallback ?? "");
    }
    function setEnvFlag(key, value) {
        const next = Object.assign({}, envDraft);
        if (value === "" || value === null || value === undefined || value === false)
            delete next[key];
        else
            next[key] = value === true ? "1" : String(value);
        envDraft = next;
    }
    function hasGsFlag(flag) {
        return (" " + gamescopeField.text + " ").includes(" " + flag + " ");
    }
    function setGsFlag(flag, on) {
        let parts = gamescopeField.text.trim().split(/\s+/).filter(p => p && p !== flag);
        if (on)
            parts.push(flag);
        gamescopeField.text = parts.join(" ");
        if (on && !tools.includes("gamescope"))
            tools = [...tools, "gamescope"];
    }
    // What Proton knows the game as, null until the answer is there.
    property var known: null
    readonly property string fixesFor: opened && tab === "windows" ? JSON.stringify([gameName, execField.text.trim(), runnerRow.runner]) : ""

    onFixesForChanged: {
        const asked = fixesFor;
        if (asked === "")
            return;
        const [name, exec, runner] = JSON.parse(asked);
        Backend.call("games.fixes", {
            "name": name,
            "exec": exec,
            "runner": runner
        }, result => {
            if (asked === root.fixesFor)
                root.known = result.error ? null : result;
        });
    }

    // What a game can be started with, and which of it this one uses.
    readonly property var toolRows: [["mangohud", "MangoHud", I18n.tr("Shows the frame rate and temperatures")], ["gamemode", "GameMode", I18n.tr("Sets the system up for speed while you play")], ["gamescope", "gamescope", I18n.tr("Scales the picture and limits the frame rate")]]
    property var launchTools: null
    property var tools: []

    function toolProblem(tool) {
        if (!launchTools)
            return "";
        if (!launchTools.installed[tool])
            return I18n.tr("Not installed");
        return tool === "gamescope" && !launchTools.vulkan ? I18n.tr("Needs Vulkan, which this graphics card doesn't have") : "";
    }

    function setTool(tool, on) {
        tools = on ? [...tools, tool] : tools.filter(entry => entry !== tool);
        if (on && tool === "gamescope" && gamescopeField.text.trim() === "")
            gamescopeField.text = "-f";
    }

    // Set while the game comes from an installer that just ran.
    property bool installed: false
    readonly property bool complete: nameField.text.trim() !== "" && (launcher !== "" || execField.text.trim() !== "")

    property string tab: "game"
    readonly property var tabs: [
        {
            "key": "game",
            "label": isNew ? I18n.tr("Game") : I18n.tr("Artwork"),
            "icon": isNew ? "stadia_controller" : "image",
            "hintButton": "previous",
            "hintKey": "Alt+1"
        },
        ...(!isNew ? [
                {
                    "key": "details",
                    "label": I18n.tr("Details"),
                    "icon": "description",
                    "hintButton": "next",
                    "hintKey": "Alt+2"
                },
                {
                    "key": "ratings",
                    "label": I18n.tr("Ratings & Time"),
                    "icon": "star",
                    "hintButton": "nextGroup",
                    "hintKey": "Alt+3"
                }
            ] : []),
        ...(isNew && windows ? [
                {
                    "key": "windows",
                    "label": I18n.tr("Wine"),
                    "icon": "window"
                }
            ] : []), ...(isNew && !externalLauncher ? [
                {
                    "key": "performance",
                    "label": I18n.tr("Other"),
                    "icon": "speed"
                },
                {
                    "key": "launch",
                    "label": I18n.tr("Advanced"),
                    "icon": "terminal"
                },
                {
                    "key": "gamescope",
                    "label": I18n.tr("Gamescope"),
                    "icon": "aspect_ratio"
                }
            ] : [])]
    readonly property int tabIndex: tabs.findIndex(entry => entry.key === tab)

    // What the user chose for each kind, with an empty address for none, and what a new game gets for the others.
    property var picks: ({})
    property var suggested: ({})
    property string suggestedFor: ""
    property int sgdbId: 0
    // Set once the user said which game on SteamGridDB it is, whatever the name.
    property bool matched: false
    property bool suggesting: false
    property int request: 0
    readonly property string gameName: nameField.text.trim()

    // Gets the focus back once the choices are closed.
    property Item openedTile: null

    signal artworkRequested(string kind)

    function chooseArt(tile) {
        openedTile = tile;
        artworkRequested(tile.kind);
    }

    function artOf(kind) {
        return picks[kind] ?? (isNew ? suggested[kind] : null) ?? null;
    }

    function hasArt(kind) {
        return picks[kind] ? picks[kind].url !== "" : !!(artOf(kind) || Games.find(game.id)?.art?.[kind]);
    }

    function pick(kind, image, match) {
        if (image.url) {
            sgdbId = match;
            matched = true;
        }
        picks = Object.assign({}, picks, {
            [kind]: image
        });
    }

    function useMatch(match) {
        sgdbId = match;
        matched = true;
        suggest();
    }

    function returnFromArtwork() {
        if (opened)
            openedTile?.forceActiveFocus(Qt.TabFocusReason);
    }

    // Asks for the artwork a new game would get, by its name or by the match that was picked.
    function suggest() {
        const name = gameName;
        const id = ++request;
        if (!isNew || !Artwork.hasKey || !matched && name.length < 2) {
            suggesting = false;
            suggested = {};
            return;
        }
        suggesting = true;
        Backend.call("art.suggest", {
            "name": name,
            "sgdbId": matched ? sgdbId : 0
        }, result => {
            if (id !== root.request)
                return;
            root.suggesting = false;
            root.suggested = result.art || {};
            root.suggestedFor = name;
            if (!root.matched)
                root.sgdbId = result.sgdbId || 0;
        });
    }

    function collectArt() {
        const current = isNew && (matched || suggestedFor === gameName) ? suggested : {};
        const all = Object.assign({}, current, picks);
        const urls = {};
        for (const kind in all)
            urls[kind] = all[kind].url;
        return urls;
    }

    Timer {
        id: typing
        interval: 600
        onTriggered: root.suggest()
    }

    onClosed: {
        typing.stop();
        request++;
    }

    function turnPage(delta) {
        tab = tabs[(tabIndex + delta + tabs.length) % tabs.length].key;
    }

    // Direct controller tab binds instead of cycling (LB = Artwork, RB = Details, RT = Ratings & Time).
    function padAction(action) {
        if (action === "previous" && tabs.length > 0) {
            tab = tabs[0].key;
            return true;
        }
        if (action === "next" && tabs.length > 1) {
            tab = tabs[1].key;
            return true;
        }
        if (action === "nextGroup" && tabs.length > 2) {
            tab = tabs[2].key;
            return true;
        }
        return false;
    }

    function addInstalled(install, choice) {
        load({
            "platform": install.platform,
            "icon": choice?.icon ?? "",
            "name": install.name,
            "exec": choice?.exec ?? "",
            "args": choice?.args ?? "",
            "dir": choice?.dir ?? install.dir,
            "runner": install.runner,
            "prefix": install.prefix
        });
        installed = true;
        nameField.forceActiveFocus();
    }

    function create(platform) {
        load({
            "platform": platform
        });
        execField.forceActiveFocus();
    }

    function createFrom(platform, path) {
        create(platform);
        execField.text = path;
    }

    function edit(existing) {
        load(existing);
        nameField.forceActiveFocus();
    }

    function load(next) {
        game = next;
        installed = false;
        failure = "";
        nameField.text = next.name || "";
        descField.text = next.description || "";
        devField.text = next.developer || "";
        pubField.text = next.publisher || "";
        releaseField.text = next.releaseDate || "";
        genresField.text = (next.genres || []).join(", ");
        langsField.text = (next.languages || []).join(", ");
        scoreField.text = next.rating ? String(next.rating) : "";
        ageField.text = next.ageRating || "";
        hltbMainField.text = next.hltbMain ? String(Number(next.hltbMain).toFixed(1)) : "";
        hltbExtraField.text = next.hltbExtra ? String(Number(next.hltbExtra).toFixed(1)) : "";
        hltbCompField.text = next.hltbComplete ? String(Number(next.hltbComplete).toFixed(1)) : "";
        achUnlField.text = next.achievementsUnlocked ? String(next.achievementsUnlocked) : "";
        achTotField.text = next.achievementsTotal ? String(next.achievementsTotal) : "";
        execField.text = next.exec || "";
        argsField.text = next.args || "";
        dirField.text = next.dir || "";
        prefixField.text = next.prefix || "";
        runnerRow.runner = next.runner || "";
        dlls.load(next.dlls || {});
        useFixes = next.noFixes !== true;
        steamRuntime = next.steamRuntime === true;
        useDXVK = next.noDxvk !== true;
        known = null;
        wrapperField.text = next.wrapper || "";
        gamescopeField.text = next.gamescope || "";
        tools = next.tools || [];
        Backend.call("games.launchTools", {}, result => {
            if (!result.error)
                root.launchTools = result;
        });
        if (windows)
            Runners.refresh();
        variables.load(next.env || {});
        envDraft = Object.assign({}, next.env || {});
        picks = {};
        suggested = {};
        suggestedFor = "";
        suggesting = false;
        matched = false;
        sgdbId = next.sgdbId || 0;
        typing.stop();
        tab = "game";
        open();
    }

    // The folder usually carries the game's name: super-meat-boy/bin/start becomes Super Meat Boy.
    function nameFrom(path) {
        const folders = path.split("/").slice(1, -1).filter(part => !/^(bin(32|64)?|game|linux\w*|win(32|64|dows)?|binaries|x86(_64)?|x64|data)$/i.test(part));
        const folder = folders.length > 0 ? folders[folders.length - 1] : path.split("/").pop();
        return folder.replace(/[-_ ](win|windows|linux)(32|64)?$/i, "").replace(/[-_]+/g, " ").trim().replace(/(^|\s)\S/g, letter => letter.toUpperCase());
    }

    function _csv(txt) {
        return String(txt || "").split(",").map(s => s.trim()).filter(s => s !== "");
    }

    function submit() {
        if (!complete)
            return;
        const art = collectArt();
        if (!isNew) {
            Backend.call("games.saveMetadata", {
                "id": game.id,
                "meta": {
                    "name": nameField.text.trim(),
                    "description": descField.text.trim(),
                    "developer": devField.text.trim(),
                    "publisher": pubField.text.trim(),
                    "releaseDate": releaseField.text.trim(),
                    "genres": _csv(genresField.text),
                    "languages": _csv(langsField.text),
                    "rating": parseInt(scoreField.text) || 0,
                    "ageRating": ageField.text.trim(),
                    "hltbMain": parseFloat(hltbMainField.text) || 0,
                    "hltbExtra": parseFloat(hltbExtraField.text) || 0,
                    "hltbComplete": parseFloat(hltbCompField.text) || 0,
                    "achievementsUnlocked": parseInt(achUnlField.text) || 0,
                    "achievementsTotal": parseInt(achTotField.text) || 0
                },
                "art": art,
                "sgdbId": matched ? sgdbId : 0
            }, result => {
                if (result.error) {
                    root.failure = result.error;
                    return;
                }
                root.close();
            });
            return;
        }
        if (!variables.valid) {
            tab = "launch";
            failure = I18n.tr("Variable names use letters, digits and underscores, and don't start with a digit.");
            return;
        }
        if (!dlls.valid) {
            tab = "windows";
            failure = I18n.tr("DLL names use letters, digits, dots, dashes and underscores.");
            return;
        }
        const mergedEnv = Object.assign({}, envDraft, variables.collect());
        Backend.call("games.save", {
            "game": {
                "id": game.id || "",
                "name": nameField.text,
                "exec": execField.text.trim(),
                "args": argsField.text.trim(),
                "dir": dirField.text.trim(),
                "hidden": game.hidden === true,
                "env": mergedEnv,
                "platform": game.platform || "",
                "launcher": launcher,
                "icon": game.icon || "",
                "runner": runnerRow.runner,
                "prefix": prefixField.text.trim(),
                "dlls": dlls.collect(),
                "noFixes": !useFixes,
                "steamRuntime": !windows && steamRuntime,
                "noDxvk": !useDXVK,
                "wrapper": wrapperField.text.trim(),
                "tools": tools,
                "gamescope": gamescopeField.text.trim()
            },
            "installed": installed,
            "art": art,
            "sgdbId": matched || suggestedFor === gameName && isNew ? sgdbId : 0
        }, result => {
            if (result.error) {
                root.failure = result.error;
                return;
            }
            root.close();
        });
    }

    title: !isNew ? I18n.tr("Edit metadata") : windows ? I18n.tr("Add a Windows game") : I18n.tr("Add a Linux game")
    popout: true
    showCancel: false
    primaryActionOverride: saveBtn
    maximumWidth: 960
    surfaceColor: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.84, (SettingsData.fsUiTransparency ?? 66) / 100))
    surfaceRadius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
    acceptEnabled: complete

    onTabChanged: {
        tabSwitchAnim.restart();
        if (opened) SoundService.playNav();
    }

    // Play navigation sound when moving focus between fields/tabs inside Edit metadata.
    property Item _lastNavFocus: null
    readonly property Item _curWinFocus: Window.activeFocusItem
    on_CurWinFocusChanged: {
        const next = _curWinFocus;
        const prev = _lastNavFocus;
        _lastNavFocus = next;
        if (!opened || !next || !prev || next === prev)
            return;
        SoundService.playNav();
    }

    Shortcut {
        sequence: "Ctrl+S"
        enabled: root.opened && root.complete
        onActivated: root.submit()
    }
    Shortcut {
        sequence: "Alt+1"
        enabled: root.opened && root.tabs.length > 0
        onActivated: root.tab = root.tabs[0].key
    }
    Shortcut {
        sequence: "Alt+2"
        enabled: root.opened && root.tabs.length > 1
        onActivated: root.tab = root.tabs[1].key
    }
    Shortcut {
        sequence: "Alt+3"
        enabled: root.opened && root.tabs.length > 2
        onActivated: root.tab = root.tabs[2].key
    }

    ParallelAnimation {
        id: tabSwitchAnim
        NumberAnimation { target: tabAnimWrap; property: "opacity"; from: 0.2; to: 1; duration: 170; easing.type: Easing.OutCubic }
        NumberAnimation { target: tabAnimShift; property: "y"; from: 10; to: 0; duration: 210; easing.type: Easing.OutCubic }
    }

    component Pane: Column {
        property string key: ""

        width: parent?.width ?? 0
        spacing: Theme.spacingM
        visible: root.tab === key
    }

    component MetaField: Column {
        id: mf
        property string icon: ""
        property string label: ""
        property color iconColor: Theme.primary
        property alias text: mfInput.text
        property string placeholderText: ""
        property real boxHeight: 38
        signal accepted

        width: parent?.width ?? 0
        spacing: 5

        function forceActiveFocus() {
            mfInput.forceActiveFocus();
        }

        Row {
            spacing: 5
            visible: mf.label !== ""
            DIcon {
                name: mf.icon
                size: 14
                color: mf.iconColor
                visible: mf.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: mf.label
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.primary
            }
        }

        Rectangle {
            width: parent.width
            height: mf.boxHeight
            radius: Math.round(height / 2)
            color: Theme.withAlpha(Theme.surfaceContainer, 0.72)
            border.width: mfInput.activeFocus ? 2 : 1
            border.color: mfInput.activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.65)

            Behavior on border.color {
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            StyledText {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                verticalAlignment: Text.AlignVCenter
                text: mf.placeholderText
                color: Theme.withAlpha(Theme.surfaceVariantText, 0.55)
                font.pixelSize: Theme.fontSizeSmall
                visible: mfInput.text === "" && mf.placeholderText !== ""
                elide: Text.ElideRight
            }

            TextInput {
                id: mfInput
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.surfaceText
                selectionColor: Theme.primary
                selectedTextColor: Theme.onPrimary
                font.family: Theme.defaultFontFamily
                font.pixelSize: Theme.fontSizeSmall
                clip: true
                selectByMouse: true
                activeFocusOnTab: true
                onAccepted: mf.accepted()
            }
        }
    }

    component MetaArea: Column {
        id: ma
        property string icon: ""
        property string label: ""
        property color iconColor: Theme.primary
        property alias text: maEdit.text
        property string placeholderText: ""
        property real boxHeight: 92

        width: parent?.width ?? 0
        spacing: 5

        function forceActiveFocus() {
            maEdit.forceActiveFocus();
        }

        Row {
            spacing: 5
            visible: ma.label !== ""
            DIcon {
                name: ma.icon
                size: 14
                color: ma.iconColor
                visible: ma.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: ma.label
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.primary
            }
        }

        Rectangle {
            width: parent.width
            height: ma.boxHeight
            radius: 14
            color: Theme.withAlpha(Theme.surfaceContainer, 0.72)
            border.width: maEdit.activeFocus ? 2 : 1
            border.color: maEdit.activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.65)
            clip: true

            Behavior on border.color {
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            StyledText {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 10
                text: ma.placeholderText
                color: Theme.withAlpha(Theme.surfaceVariantText, 0.55)
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.Wrap
                visible: maEdit.text === "" && ma.placeholderText !== ""
            }

            Flickable {
                id: maFlick
                anchors.fill: parent
                anchors.margins: 1
                contentWidth: width
                contentHeight: Math.max(height, maEdit.contentHeight + 20)
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                TextEdit {
                    id: maEdit
                    width: maFlick.width - 28
                    x: 14
                    y: 10
                    height: Math.max(maFlick.height - 20, contentHeight)
                    color: Theme.surfaceText
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    font.family: Theme.defaultFontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    activeFocusOnTab: true
                    onCursorRectangleChanged: {
                        const top = cursorRectangle.y;
                        const bot = cursorRectangle.y + cursorRectangle.height + 20;
                        if (top < maFlick.contentY)
                            maFlick.contentY = Math.max(0, top);
                        else if (bot > maFlick.contentY + maFlick.height)
                            maFlick.contentY = Math.min(maFlick.contentHeight - maFlick.height, bot - maFlick.height);
                    }
                }
            }
        }
    }

    component MetaCard: Rectangle {
        default property alias inner: cardCol.data
        width: parent?.width ?? 0
        implicitHeight: cardCol.implicitHeight + 28
        radius: Theme.cornerRadiusL
        color: Theme.withAlpha(Theme.surfaceContainerLow, 0.85)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.6)

        Column {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: Theme.spacingM
        }
    }

    // Custom modal header with icon (popout: true removes empty default DWindowHeader gap)
    Row {
        id: editorHeader
        width: parent.width
        spacing: Theme.spacingS
        bottomPadding: 2

        Rectangle {
            width: 32
            height: 32
            radius: 10
            color: Theme.withAlpha(Theme.primary, 0.16)
            anchors.verticalCenter: parent.verticalCenter

            DIcon {
                anchors.centerIn: parent
                name: root.isNew ? "stadia_controller" : "edit_note"
                size: 20
                color: Theme.primary
            }
        }

        StyledText {
            text: root.title
            font.pixelSize: Theme.fontSizeXLarge
            font.weight: Font.Bold
            color: Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            width: parent.width - 44
        }
    }

    Row {
        width: parent.width
        spacing: Theme.spacingS
        visible: root.failure !== ""

        DIcon {
            id: failureIcon
            name: "error"
            size: Theme.iconSizeMedium
            color: Theme.error
        }

        StyledText {
            width: parent.width - failureIcon.width - parent.spacing
            text: root.failure
            color: Theme.error
            wrapMode: Text.Wrap
        }
    }

    SidePanes {
        id: panes

        // Fixed height across tabs — left side (Cover + Tabs) fills 100% top to bottom; Cancel/Save sit at the bottom of the right side only.
        readonly property real fixedHeight: Math.max(460, Math.min(600, root.height - 170))
        height: fixedHeight
        sideWidth: 260
        segmented: true
        fillHeader: true
        framed: false
        tabs: root.tabs
        current: root.tab
        onPicked: key => root.tab = key

        header: ArtworkTile {
            width: parent?.width ?? 236
            height: parent?.height ?? 350
            radius: Theme.cornerRadiusL
            editor: root
            kind: "grid"
            label: I18n.tr("Cover")
        }

        PaneScroll {
            shown: root.tab

            Item {
                id: tabAnimWrap
                width: parent.width
                implicitHeight: tabPanesCol.implicitHeight
                transform: Translate { id: tabAnimShift; y: 0 }

                Column {
                    id: tabPanesCol
                    width: parent.width

            Pane {
                id: artPane
                key: "game"
                height: panes.paneContentHeight
                spacing: 12

                MetaField {
                    id: nameField
                    width: parent.width
                    icon: "badge"
                    label: I18n.tr("Name")
                    onTextChanged: {
                        if (root.isNew && !root.matched)
                            typing.restart();
                    }
                    onAccepted: root.submit()
                }

                PathField {
                    id: execField
                    width: parent.width
                    visible: root.isNew && !root.externalLauncher
                    label: root.windows ? I18n.tr("Executable file") : I18n.tr("Executable, AppImage or start script")
                    dialogTitle: I18n.tr("Choose the file that starts the game")
                    startDir: root.game.dir || (SettingsData.gamesFolders[0] ?? "")
                    onAccepted: root.submit()
                    onPicked: path => {
                        dirField.text = path.slice(0, path.lastIndexOf("/")) || "/";
                        if (nameField.text.trim() === "")
                            nameField.text = root.nameFrom(path);
                    }
                }

                Row {
                    id: artHeaderRow
                    spacing: 5
                    DIcon {
                        name: "image"
                        size: 14
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("Artwork")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.primary
                    }
                }

                Column {
                    id: artGrid
                    readonly property real usedH: nameField.height + (execField.visible ? execField.height + artPane.spacing : 0) + artHeaderRow.height + artPane.spacing * 2
                    readonly property real totalH: Math.max(220, panes.paneContentHeight - usedH)
                    readonly property real bannerH: Math.round((totalH - Theme.spacingS) * 0.58)
                    readonly property real bottomH: Math.max(96, totalH - bannerH - Theme.spacingS)

                    width: parent.width
                    spacing: Theme.spacingS

                    Row {
                        width: parent.width
                        height: artGrid.bannerH
                        spacing: Theme.spacingS

                        ArtworkTile {
                            id: coverFallback
                            visible: !panes.wide
                            width: 120
                            height: parent.height
                            radius: Theme.cornerRadiusL
                            editor: root
                            kind: "grid"
                            label: I18n.tr("Cover")
                        }

                        ArtworkTile {
                            width: parent.width - (coverFallback.visible ? coverFallback.width + Theme.spacingS : 0)
                            height: parent.height
                            radius: Theme.cornerRadiusL
                            editor: root
                            kind: "hero"
                            label: I18n.tr("Banner")
                        }
                    }

                    Row {
                        width: parent.width
                        height: artGrid.bottomH
                        spacing: Theme.spacingS

                        ArtworkTile {
                            width: (parent.width - Theme.spacingS) / 2
                            height: parent.height
                            radius: Theme.cornerRadiusL
                            editor: root
                            kind: "logo"
                            label: I18n.tr("Logo")
                            crop: false
                        }

                        ArtworkTile {
                            width: (parent.width - Theme.spacingS) / 2
                            height: parent.height
                            radius: Theme.cornerRadiusL
                            editor: root
                            kind: "icon"
                            label: I18n.tr("Icon")
                            crop: false
                        }
                    }
                }
            }

            Pane {
                key: "details"
                spacing: 12

                MetaArea {
                    id: descField
                    icon: "notes"
                    label: I18n.tr("Description")
                    placeholderText: I18n.tr("Write a summary of the game...")
                    boxHeight: 168
                }

                MetaArea {
                    id: devField
                    icon: "code"
                    label: I18n.tr("Developer")
                    placeholderText: I18n.tr("Studio or collaborating developers")
                    boxHeight: 68
                }

                Row {
                    width: parent.width
                    spacing: Theme.spacingS

                    MetaField {
                        id: pubField
                        width: Math.round((parent.width - Theme.spacingS) * 0.64)
                        icon: "business"
                        label: I18n.tr("Publisher")
                    }

                    MetaField {
                        id: releaseField
                        width: parent.width - pubField.width - Theme.spacingS
                        icon: "calendar_today"
                        label: I18n.tr("Release date")
                        placeholderText: "2022-09-27"
                    }
                }

                MetaArea {
                    id: genresField
                    icon: "category"
                    label: I18n.tr("Genres (comma-separated)")
                    placeholderText: "Action, Adventure, Indie"
                    boxHeight: 62
                }

                MetaArea {
                    id: langsField
                    icon: "translate"
                    label: I18n.tr("Languages (comma-separated)")
                    placeholderText: "English, French, Japanese"
                    boxHeight: 86
                }
            }

            Pane {
                key: "ratings"
                spacing: 14

                MetaCard {
                    Row {
                        spacing: 6
                        DIcon { name: "star"; size: 16; color: "#f5c451"; anchors.verticalCenter: parent.verticalCenter }
                        StyledText {
                            text: I18n.tr("Ratings")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: Theme.spacingM

                        MetaField {
                            id: scoreField
                            width: (parent.width - Theme.spacingM) / 2
                            icon: "star"
                            iconColor: "#f5c451"
                            label: I18n.tr("Score (0–100)")
                            placeholderText: "83"
                            boxHeight: 40
                        }

                        MetaField {
                            id: ageField
                            width: (parent.width - Theme.spacingM) / 2
                            icon: "shield"
                            label: I18n.tr("Age rating (numeric)")
                            placeholderText: "12"
                            boxHeight: 40
                        }
                    }
                }

                MetaCard {
                    Row {
                        spacing: 7
                        Image {
                            width: 18
                            height: 18
                            source: Qt.resolvedUrl("../../Assets/logos/hltb.png")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        StyledText {
                            text: I18n.tr("HowLongToBeat (hours)")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: Theme.spacingM

                        MetaField {
                            id: hltbMainField
                            width: (parent.width - Theme.spacingM * 2) / 3
                            icon: "schedule"
                            label: I18n.tr("Main")
                            placeholderText: "10.3"
                            boxHeight: 40
                        }

                        MetaField {
                            id: hltbExtraField
                            width: (parent.width - Theme.spacingM * 2) / 3
                            icon: "add_circle"
                            iconColor: "#66cc33"
                            label: I18n.tr("Main + Extra")
                            placeholderText: "14.5"
                            boxHeight: 40
                        }

                        MetaField {
                            id: hltbCompField
                            width: (parent.width - Theme.spacingM * 2) / 3
                            icon: "emoji_events"
                            iconColor: "#ff8c2a"
                            label: I18n.tr("Completionist")
                            placeholderText: "20.7"
                            boxHeight: 40
                        }
                    }
                }

                MetaCard {
                    Row {
                        spacing: 6
                        DIcon { name: "emoji_events"; size: 16; color: "#f5c451"; anchors.verticalCenter: parent.verticalCenter }
                        StyledText {
                            text: I18n.tr("Achievements")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: Theme.spacingM

                        MetaField {
                            id: achUnlField
                            width: (parent.width - Theme.spacingM) / 2
                            icon: "emoji_events"
                            iconColor: "#f5c451"
                            label: I18n.tr("Unlocked")
                            placeholderText: "0"
                            boxHeight: 40
                        }

                        MetaField {
                            id: achTotField
                            width: (parent.width - Theme.spacingM) / 2
                            icon: "flag"
                            label: I18n.tr("Total")
                            placeholderText: "41"
                            boxHeight: 40
                        }
                    }
                }
            }

            Pane {
                key: "windows"

                DialogSection {
                    title: I18n.tr("Runner")

                    SettingsGroup {
                        RunnerRow {
                            id: runnerRow
                        }

                        SettingsToggleRow {
                            text: I18n.tr("Game fixes")
                            description: {
                                if (!root.known)
                                    return "";
                                if (!root.known.proton)
                                    return I18n.tr("Only with Proton");
                                return root.known.fixes.found ? I18n.tr("Known for %1").arg(root.known.fixes.title) : I18n.tr("None known for this game");
                            }
                            checked: root.useFixes
                            enabled: root.known?.proton === true
                            onToggled: on => root.useFixes = on
                        }

                        SettingsToggleRow {
                            text: I18n.tr("DXVK")
                            description: {
                                if (!root.known)
                                    return "";
                                if (root.known.proton)
                                    return I18n.tr("Part of Proton");
                                return root.known.vulkan ? I18n.tr("Direct3D through Vulkan") : I18n.tr("Needs Vulkan");
                            }
                            checked: root.useDXVK && root.known?.vulkan !== false
                            enabled: root.known?.vulkan === true && root.known?.proton === false
                            onToggled: on => root.useDXVK = on
                        }
                    }

                    PathField {
                        id: prefixField
                        width: parent.width
                        folder: true
                        label: I18n.tr("Windows prefix")
                        placeholder: I18n.tr("A new one for this game")
                        dialogTitle: I18n.tr("Choose the prefix folder")
                        onAccepted: root.submit()
                    }
                }

                DialogSection {
                    title: I18n.tr("Graphics & translation")

                    SettingsGroup {
                        SettingsToggleRow {
                            text: I18n.tr("NVAPI / DLSS")
                            description: I18n.tr("Enable NVIDIA NVAPI / DLSS support in Proton")
                            checked: root.envFlag("PROTON_ENABLE_NVAPI") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_NVAPI", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Upgrade FSR 3.1 to FSR 4")
                            description: I18n.tr("Replace the game FSR 3.1 DLL with FSR 4 when supported")
                            checked: root.envFlag("PROTON_FSR4_UPGRADE") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_FSR4_UPGRADE", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Upgrade DLSS / Streamline")
                            description: I18n.tr("Use newer DLSS and Streamline DLLs")
                            checked: root.envFlag("PROTON_DLSS_UPGRADE") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_DLSS_UPGRADE", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Enable OptiScaler")
                            description: I18n.tr("Inject OptiScaler to remap DLSS, FSR and XeSS upscalers")
                            checked: root.envFlag("PROTON_OPTISCALER") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_OPTISCALER", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("HDR")
                            description: I18n.tr("Ask Proton to expose HDR output to the game")
                            checked: root.envFlag("PROTON_ENABLE_HDR") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_HDR", on ? "1" : "")
                        }
                    }
                }

                DialogSection {
                    title: I18n.tr("Performance")

                    SettingsGroup {
                        SettingsToggleRow {
                            text: I18n.tr("Fsync fallback")
                            description: I18n.tr("Use fsync only when NTSync is unavailable")
                            checked: root.envFlag("WINEFSYNC") === "1"
                            onToggled: on => root.setEnvFlag("WINEFSYNC", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Disable NTSync (troubleshooting)")
                            description: I18n.tr("Fall back to fsync/wineserver when a game hangs or stutters")
                            checked: root.envFlag("PROTON_NO_NTSYNC") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_NO_NTSYNC", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Force Wine-Wayland (experimental)")
                            description: I18n.tr("Run the game through the experimental Wine-Wayland driver")
                            checked: root.envFlag("PROTON_ENABLE_WAYLAND") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_WAYLAND", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Force new WoW64 mode")
                            description: I18n.tr("Run 32-bit games inside a 64-bit prefix")
                            checked: root.envFlag("PROTON_USE_WOW64") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_USE_WOW64", on ? "1" : "")
                        }
                    }
                }

                DialogSection {
                    title: I18n.tr("Tools")
                    visible: !root.isNew

                    Row {
                        spacing: Theme.spacingS
                        DButton {
                            variant: "tonal"
                            iconName: "tune"
                            text: I18n.tr("Winecfg")
                            onClicked: Games.runTool(root.game)
                        }
                        DButton {
                            variant: "tonal"
                            iconName: "play_arrow"
                            text: I18n.tr("Run EXE on prefix")
                            onClicked: Games.pickTool(root.game)
                        }
                    }
                }

                DialogSection {
                    title: I18n.tr("DLL overrides")
                    headerActions: DButton {
                        variant: "text"
                        iconName: "add"
                        text: I18n.tr("Add")
                        onClicked: dlls.add()
                    }

                    SettingsGroup {
                        DllList {
                            id: dlls
                            width: parent.width
                            emptyText: I18n.tr("None. Some mods and patches ask for these, such as winhttp.")
                        }
                    }
                }
            }

            Pane {
                key: "launch"

                DialogSection {
                    title: I18n.tr("Launch options")

                    SettingsGroup {
                        SettingsToggleRow {
                            text: I18n.tr("Enable verbose logs")
                            description: I18n.tr("Record a detailed Proton log on every launch")
                            checked: root.envFlag("PROTON_LOG") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_LOG", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            visible: !root.windows
                            text: I18n.tr("Steam runtime")
                            description: Runners.umu.python || Runners.umu.from === "system" ? I18n.tr("For games that don't open. Downloaded the first time.") : I18n.tr("Needs Python")
                            checked: root.steamRuntime
                            enabled: checked || Runners.umu.python || Runners.umu.from === "system"
                            onToggled: on => root.steamRuntime = on
                        }
                    }

                    DTextField {
                        id: argsField
                        width: parent.width
                        outlined: true
                        labelText: I18n.tr("Arguments")
                        onAccepted: root.submit()
                    }

                    PathField {
                        id: dirField
                        width: parent.width
                        folder: true
                        label: I18n.tr("Working folder")
                        placeholder: I18n.tr("The executable's own folder")
                        dialogTitle: I18n.tr("Choose the working folder")
                        onAccepted: root.submit()
                    }

                    DTextField {
                        id: wrapperField
                        width: parent.width
                        outlined: true
                        labelText: I18n.tr("Command in front of the game")
                        onAccepted: root.submit()
                    }
                }

                DialogSection {
                    title: I18n.tr("Environment variables")
                    headerActions: DButton {
                        variant: "text"
                        iconName: "add"
                        text: I18n.tr("Add")
                        onClicked: variables.add()
                    }

                    SettingsGroup {
                        VariableList {
                            id: variables
                            width: parent.width
                            emptyText: I18n.tr("None. The game gets these when it starts.")
                        }
                    }
                }
            }

            Pane {
                key: "performance"

                DialogSection {
                    title: I18n.tr("Performance & overlays")

                    SettingsGroup {
                        SettingsToggleRow {
                            text: I18n.tr("Show FPS (DX9, 10 and 11)")
                            description: I18n.tr("Draw a frame rate counter on top of the game")
                            checked: root.envFlag("DXVK_HUD") !== ""
                            onToggled: on => root.setEnvFlag("DXVK_HUD", on ? "fps" : "")
                        }

                        Repeater {
                            model: root.toolRows.filter(r => r[0] !== "gamescope")

                            SettingsToggleRow {
                                required property var modelData
                                readonly property string problem: root.toolProblem(modelData[0])

                                text: modelData[1]
                                description: problem || modelData[2]
                                checked: root.tools.includes(modelData[0])
                                enabled: checked || root.launchTools !== null && problem === ""
                                onToggled: on => root.setTool(modelData[0], on)
                            }
                        }

                        SettingsToggleRow {
                            text: I18n.tr("PRIME render offload")
                            description: I18n.tr("Run the game on the dedicated NVIDIA GPU instead of integrated")
                            checked: root.envFlag("__NV_PRIME_RENDER_OFFLOAD") === "1"
                            onToggled: on => {
                                root.setEnvFlag("__NV_PRIME_RENDER_OFFLOAD", on ? "1" : "");
                                root.setEnvFlag("__GLX_VENDOR_LIBRARY_NAME", on ? "nvidia" : "");
                            }
                        }
                    }
                }
            }

            Pane {
                key: "gamescope"

                DialogSection {
                    title: I18n.tr("Gamescope")

                    SettingsGroup {
                        SettingsToggleRow {
                            text: I18n.tr("Enable gamescope")
                            description: root.toolProblem("gamescope") || I18n.tr("Scales the picture and limits the frame rate")
                            checked: root.tools.includes("gamescope")
                            enabled: checked || (root.launchTools !== null && root.toolProblem("gamescope") === "")
                            onToggled: on => root.setTool("gamescope", on)
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Enable force grab cursor")
                            description: I18n.tr("Always use relative mouse mode")
                            checked: root.hasGsFlag("--force-grab-cursor")
                            onToggled: on => root.setGsFlag("--force-grab-cursor", on)
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Enable HDR")
                            description: I18n.tr("Ask gamescope to enable HDR output")
                            checked: root.hasGsFlag("--hdr-enabled")
                            onToggled: on => root.setGsFlag("--hdr-enabled", on)
                        }
                        SettingsToggleRow {
                            text: I18n.tr("Enable adaptive sync (VRR)")
                            description: I18n.tr("Enable variable refresh rate when supported")
                            checked: root.hasGsFlag("--adaptive-sync")
                            onToggled: on => root.setGsFlag("--adaptive-sync", on)
                        }
                    }

                    DTextField {
                        id: gamescopeField
                        width: parent.width
                        outlined: true
                        labelText: I18n.tr("Additional options")
                        onAccepted: root.submit()
                    }
                }
            }
                }
            }
        }

        paneFooter: Row {
            width: parent?.width ?? 0
            height: 44
            spacing: 4

            StyledButton {
                id: cancelBtn
                readonly property real outerR: 22
                readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                width: Math.round((parent.width - parent.spacing) / 2)
                height: parent.height
                topLeftRadius: outerR
                bottomLeftRadius: outerR
                topRightRadius: innerR
                bottomRightRadius: innerR
                color: Theme.surfaceContainerHighest
                border.width: visualFocus ? 2 : 1
                border.color: visualFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.55)
                onClicked: root.cancelAction()

                Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                StateLayer { control: cancelBtn; stateColor: Theme.surfaceText }

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    DIcon {
                        name: "close"
                        size: 18
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("Cancel")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PadButton {
                        visible: Gamepad.hinting
                        button: "back"
                        size: 16
                        tint: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: !Gamepad.hinting
                        height: 20
                        width: cancelHintTxt.implicitWidth + 10
                        radius: 6
                        color: Theme.withAlpha(Theme.surfaceText, 0.12)
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            id: cancelHintTxt
                            anchors.centerIn: parent
                            text: "Esc"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }

            StyledButton {
                id: saveBtn
                readonly property real outerR: 22
                readonly property real innerR: (hovered || visualFocus) ? 22 : 6
                width: parent.width - cancelBtn.width - parent.spacing
                height: parent.height
                topLeftRadius: innerR
                bottomLeftRadius: innerR
                topRightRadius: outerR
                bottomRightRadius: outerR
                enabled: root.acceptEnabled
                color: enabled ? Theme.primary : Theme.surfaceContainerHighest
                border.width: visualFocus ? 2 : 0
                border.color: Theme.focusRingColor
                onClicked: root.submit()

                Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                StateLayer { control: saveBtn; stateColor: Theme.onPrimary; disabled: !saveBtn.enabled }

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    DIcon {
                        name: root.isNew ? "add" : "save"
                        size: 18
                        color: saveBtn.enabled ? Theme.onPrimary : Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: root.isNew ? I18n.tr("Add") : I18n.tr("Save")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: saveBtn.enabled ? Theme.onPrimary : Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PadButton {
                        visible: Gamepad.hinting
                        button: "settings"
                        size: 16
                        tint: saveBtn.enabled ? Theme.onPrimary : Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: !Gamepad.hinting
                        height: 20
                        width: saveHintTxt.implicitWidth + 10
                        radius: 6
                        color: saveBtn.enabled ? Theme.withAlpha(Theme.onPrimary, 0.2) : Theme.withAlpha(Theme.surfaceText, 0.1)
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            id: saveHintTxt
                            anchors.centerIn: parent
                            text: "Ctrl+S"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: saveBtn.enabled ? Theme.onPrimary : Theme.surfaceVariantText
                        }
                    }
                }
            }
        }
    }

    actions: []
}
