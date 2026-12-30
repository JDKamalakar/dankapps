import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Settings
import qs.Services
import qs.Widgets

// Dedicated runtime & environment settings popup (Wine/Proton, Executable, Overlays, Advanced, Gamescope).
// Kept separate from GameEditor.qml which is for metadata & artwork.
OverlayDialog {
    id: root

    popout: true
    showCancel: false
    primaryActionOverride: saveBtn
    surfaceColor: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.84, (SettingsData.fsUiTransparency ?? 66) / 100))
    surfaceRadius: SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL
    property var game: ({})
    property string failure: ""
    readonly property string launcher: game.launcher || ""
    readonly property string launcherKind: launcher.split(":")[0]
    readonly property bool externalLauncher: ["steam", "lutris", "heroic"].includes(launcherKind)
    readonly property bool windows: Games.isWindows(game) && !externalLauncher
    property bool useFixes: true
    property bool steamRuntime: false
    property bool useDXVK: true
    property var known: null
    property var launchTools: null
    property var tools: []
    property var envDraft: ({})

    readonly property var toolRows: [
        ["mangohud", "MangoHud", I18n.tr("Shows the frame rate and temperatures"), "speed"],
        ["gamemode", "GameMode", I18n.tr("Sets the system up for speed while you play"), "bolt"],
        ["gamescope", "gamescope", I18n.tr("Scales the picture and limits the frame rate"), "aspect_ratio"]
    ]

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

    readonly property string fixesFor: opened && tab === "wine" ? JSON.stringify([game.name || "", execField.text.trim(), runnerRow.runner]) : ""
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

    property string tab: "wine"
    readonly property var tabs: {
        const list = [
            ...(windows ? [{
                "key": "wine",
                "label": I18n.tr("Wine"),
                "icon": "window"
            }] : []),
            {
                "key": "gamescope",
                "label": I18n.tr("Gamescope"),
                "icon": "aspect_ratio"
            },
            {
                "key": "other",
                "label": I18n.tr("Other"),
                "icon": "speed"
            },
            {
                "key": "advanced",
                "label": I18n.tr("Advanced"),
                "icon": "terminal"
            }
        ];
        const binds = ["previous", "next", "previousGroup", "nextGroup"];
        return list.map((t, i) => Object.assign({}, t, {
            "hintButton": binds[i] ?? "",
            "hintKey": "Alt+" + (i + 1)
        }));
    }

    function padAction(action) {
        const binds = ["previous", "next", "previousGroup", "nextGroup"];
        const idx = binds.indexOf(action);
        if (idx >= 0 && idx < tabs.length) {
            tab = tabs[idx].key;
            return true;
        }
        return false;
    }

    onTabChanged: {
        tabSwitchAnim.restart();
        if (opened) SoundService.playNav();
    }

    // Play navigation sound when moving focus between controls/tabs inside Environment editor.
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

    Shortcut { sequence: "Ctrl+S"; enabled: root.opened; onActivated: root.submit() }
    Shortcut { sequence: "Alt+1"; enabled: root.opened && root.tabs.length > 0; onActivated: root.tab = root.tabs[0].key }
    Shortcut { sequence: "Alt+2"; enabled: root.opened && root.tabs.length > 1; onActivated: root.tab = root.tabs[1].key }
    Shortcut { sequence: "Alt+3"; enabled: root.opened && root.tabs.length > 2; onActivated: root.tab = root.tabs[2].key }
    Shortcut { sequence: "Alt+4"; enabled: root.opened && root.tabs.length > 3; onActivated: root.tab = root.tabs[3].key }

    ParallelAnimation {
        id: tabSwitchAnim
        NumberAnimation { target: envTabAnimWrap; property: "opacity"; from: 0.2; to: 1; duration: 170; easing.type: Easing.OutCubic }
        NumberAnimation { target: envTabAnimShift; property: "y"; from: 10; to: 0; duration: 210; easing.type: Easing.OutCubic }
    }

    function edit(existing) {
        game = existing || {};
        failure = "";
        execField.text = game.exec || "";
        argsField.text = game.args || "";
        dirField.text = game.dir || "";
        prefixField.text = game.prefix || "";
        runnerRow.runner = game.runner || "";
        dlls.load(game.dlls || {});
        useFixes = game.noFixes !== true;
        steamRuntime = game.steamRuntime === true;
        useDXVK = game.noDxvk !== true;
        known = null;
        wrapperField.text = game.wrapper || "";
        gamescopeField.text = game.gamescope || "";
        tools = game.tools || [];
        variables.load(game.env || {});
        envDraft = Object.assign({}, game.env || {});
        Backend.call("games.launchTools", {}, result => {
            if (!result.error)
                root.launchTools = result;
        });
        if (windows)
            Runners.refresh();
        tab = windows ? "wine" : "gamescope";
        open();
    }

    function submit() {
        if (!variables.valid) {
            tab = "advanced";
            failure = I18n.tr("Variable names use letters, digits and underscores, and don't start with a digit.");
            return;
        }
        if (!dlls.valid) {
            tab = "wine";
            failure = I18n.tr("DLL names use letters, digits, dots, dashes and underscores.");
            return;
        }
        const mergedEnv = Object.assign({}, envDraft, variables.collect());
        Backend.call("games.save", {
            "game": {
                "id": game.id || "",
                "name": game.name || "",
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
            }
        }, result => {
            if (result.error) {
                root.failure = result.error;
                return;
            }
            root.close();
        });
    }

    title: game?.name ? I18n.tr("Environment · %1").arg(game.name) : I18n.tr("Environment")
    maximumWidth: 960

    component Pane: Column {
        property string key: ""
        width: parent?.width ?? 0
        spacing: Theme.spacingL
        visible: root.tab === key
    }

    component EnvField: Column {
        id: ef
        property string icon: ""
        property string label: ""
        property color iconColor: Theme.primary
        property alias text: efInput.text
        property string placeholderText: ""
        property real boxHeight: 38
        signal accepted

        width: parent?.width ?? 0
        spacing: 5

        Row {
            spacing: 5
            visible: ef.label !== ""
            DIcon {
                name: ef.icon
                size: 14
                color: ef.iconColor
                visible: ef.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: ef.label
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.primary
            }
        }

        Rectangle {
            width: parent.width
            height: ef.boxHeight
            radius: Math.round(height / 2)
            color: Theme.withAlpha(Theme.surfaceContainer, 0.72)
            border.width: efInput.activeFocus ? 2 : 1
            border.color: efInput.activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.65)

            Behavior on border.color {
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            StyledText {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                verticalAlignment: Text.AlignVCenter
                text: ef.placeholderText
                color: Theme.withAlpha(Theme.surfaceVariantText, 0.55)
                font.pixelSize: Theme.fontSizeSmall
                visible: efInput.text === "" && ef.placeholderText !== ""
                elide: Text.ElideRight
            }

            TextInput {
                id: efInput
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
                onAccepted: ef.accepted()
            }
        }
    }

    // Custom modal header with tv_options_input_settings icon badge (matching Edit metadata modal)
    Row {
        id: envHeader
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
                name: "tv_options_input_settings"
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
        id: envPanes
        readonly property real fixedHeight: Math.max(460, Math.min(600, root.height - 170))
        height: fixedHeight
        sideWidth: 260
        segmented: true
        fillHeader: true
        framed: false
        tabs: root.tabs
        current: root.tab
        onPicked: key => root.tab = key

        header: ClippingRectangle {
            width: parent?.width ?? 260
            height: parent?.height ?? 320
            radius: Theme.cornerRadiusL
            color: Theme.surfaceContainerLow

            GameArt {
                anchors.fill: parent
                game: root.game
                kind: "grid"
                iconSize: 48
            }
        }

        PaneScroll {
            shown: root.tab

            Item {
                id: envTabAnimWrap
                width: parent.width
                implicitHeight: envTabPanesCol.implicitHeight
                transform: Translate { id: envTabAnimShift; y: 0 }

                Column {
                    id: envTabPanesCol
                    width: parent.width

            Pane {
                key: "wine"

                DialogSection {
                    iconName: "window"
                    title: I18n.tr("Wine")

                    SettingsGroup {
                        RunnerRow {
                            id: runnerRow
                        }
                    }

                    PathField {
                        id: execField
                        width: parent.width
                        visible: !root.externalLauncher
                        label: I18n.tr("Executable file")
                        dialogTitle: I18n.tr("Choose the file that starts the game")
                        startDir: root.game.dir || (SettingsData.gamesFolders[0] ?? "")
                        onAccepted: root.submit()
                        onPicked: path => {
                            if (dirField.text.trim() === "")
                                dirField.text = path.slice(0, path.lastIndexOf("/")) || "/";
                        }
                    }

                    PathField {
                        id: prefixField
                        width: parent.width
                        folder: true
                        label: I18n.tr("WinePrefix folder")
                        placeholder: I18n.tr("A new one for this game")
                        dialogTitle: I18n.tr("Choose the prefix folder")
                        onAccepted: root.submit()
                    }
                }

                DialogSection {
                    iconName: "auto_awesome"
                    title: I18n.tr("Graphics & translation")

                    SettingsGroup {
                        SettingsToggleRow {
                            iconName: "layers"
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
                        SettingsToggleRow {
                            iconName: "memory"
                            text: I18n.tr("NVAPI / DLSS")
                            description: I18n.tr("Enable NVIDIA NVAPI / DLSS support in Proton")
                            checked: root.envFlag("PROTON_ENABLE_NVAPI") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_NVAPI", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "auto_awesome"
                            text: I18n.tr("Upgrade FSR 3.1 to FSR 4")
                            description: I18n.tr("Replace the game FSR 3.1 DLL with FSR 4 when supported")
                            checked: root.envFlag("PROTON_FSR4_UPGRADE") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_FSR4_UPGRADE", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "upgrade"
                            text: I18n.tr("Upgrade DLSS / Streamline")
                            description: I18n.tr("Use newer DLSS and Streamline DLLs")
                            checked: root.envFlag("PROTON_DLSS_UPGRADE") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_DLSS_UPGRADE", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "tune"
                            text: I18n.tr("Enable OptiScaler")
                            description: I18n.tr("Inject OptiScaler to remap DLSS, FSR and XeSS upscalers")
                            checked: root.envFlag("PROTON_OPTISCALER") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_OPTISCALER", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "hdr_on"
                            text: I18n.tr("HDR")
                            description: I18n.tr("Ask Proton to expose HDR output to the game")
                            checked: root.envFlag("PROTON_ENABLE_HDR") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_HDR", on ? "1" : "")
                        }
                    }
                }

                DialogSection {
                    iconName: "speed"
                    title: I18n.tr("Performance")

                    SettingsGroup {
                        SettingsToggleRow {
                            iconName: "sync"
                            text: I18n.tr("Fsync fallback")
                            description: I18n.tr("Use fsync only when NTSync is unavailable")
                            checked: root.envFlag("WINEFSYNC") === "1"
                            onToggled: on => root.setEnvFlag("WINEFSYNC", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "sync_disabled"
                            text: I18n.tr("Disable NTSync (troubleshooting)")
                            description: I18n.tr("Fall back to fsync/wineserver when a game hangs or stutters")
                            checked: root.envFlag("PROTON_NO_NTSYNC") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_NO_NTSYNC", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "desktop_windows"
                            text: I18n.tr("Force Wine-Wayland (experimental)")
                            description: I18n.tr("Run the game through the experimental Wine-Wayland driver")
                            checked: root.envFlag("PROTON_ENABLE_WAYLAND") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_ENABLE_WAYLAND", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "developer_board"
                            text: I18n.tr("Force new WoW64 mode")
                            description: I18n.tr("Run 32-bit games inside a 64-bit prefix")
                            checked: root.envFlag("PROTON_USE_WOW64") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_USE_WOW64", on ? "1" : "")
                        }
                    }
                }

                DialogSection {
                    iconName: "build"
                    title: I18n.tr("Tools")
                    visible: !!root.game?.id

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
                    iconName: "extension"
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
                key: "other"

                DialogSection {
                    iconName: "speed"
                    title: I18n.tr("Performance & overlays")

                    SettingsGroup {
                        SettingsToggleRow {
                            iconName: "monitoring"
                            text: I18n.tr("Show FPS (DX9, 10 and 11)")
                            description: I18n.tr("Draw a frame rate counter on top of the game")
                            checked: root.envFlag("DXVK_HUD") !== ""
                            onToggled: on => root.setEnvFlag("DXVK_HUD", on ? "fps" : "")
                        }

                        SettingsToggleRow {
                            iconName: "speed"
                            text: "MangoHud"
                            description: root.toolProblem("mangohud") || I18n.tr("Shows the frame rate and temperatures")
                            checked: root.tools.includes("mangohud")
                            enabled: checked || (root.launchTools !== null && root.toolProblem("mangohud") === "")
                            onToggled: on => root.setTool("mangohud", on)
                        }

                        SettingsToggleRow {
                            iconName: "bolt"
                            text: "GameMode"
                            description: root.toolProblem("gamemode") || I18n.tr("Sets the system up for speed while you play")
                            checked: root.tools.includes("gamemode")
                            enabled: checked || (root.launchTools !== null && root.toolProblem("gamemode") === "")
                            onToggled: on => root.setTool("gamemode", on)
                        }

                        SettingsToggleRow {
                            iconName: "memory"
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
                key: "advanced"

                DialogSection {
                    iconName: "terminal"
                    title: I18n.tr("Launch options")

                    SettingsGroup {
                        SettingsToggleRow {
                            iconName: "article"
                            text: I18n.tr("Enable verbose logs")
                            description: I18n.tr("Record a detailed Proton log on every launch")
                            checked: root.envFlag("PROTON_LOG") === "1"
                            onToggled: on => root.setEnvFlag("PROTON_LOG", on ? "1" : "")
                        }
                        SettingsToggleRow {
                            iconName: "build"
                            visible: root.windows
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
                            iconName: "inventory_2"
                            visible: !root.windows
                            text: I18n.tr("Steam runtime")
                            description: Runners.umu.python || Runners.umu.from === "system" ? I18n.tr("For games that don't open. Downloaded the first time.") : I18n.tr("Needs Python")
                            checked: root.steamRuntime
                            enabled: checked || Runners.umu.python || Runners.umu.from === "system"
                            onToggled: on => root.steamRuntime = on
                        }
                    }

                    EnvField {
                        id: argsField
                        icon: "code"
                        label: I18n.tr("Game arguments")
                        placeholderText: "--windowed --novid"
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

                    EnvField {
                        id: wrapperField
                        icon: "terminal"
                        label: I18n.tr("Wrapper command")
                        placeholderText: "nice -n -5"
                        onAccepted: root.submit()
                    }
                }

                DialogSection {
                    iconName: "code"
                    title: I18n.tr("Environment variables")
                    headerActions: DButton {
                        variant: "tonal"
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
                key: "gamescope"

                DialogSection {
                    iconName: "aspect_ratio"
                    title: I18n.tr("Gamescope")

                    SettingsGroup {
                        SettingsToggleRow {
                            iconName: "aspect_ratio"
                            text: I18n.tr("Enable gamescope")
                            description: root.toolProblem("gamescope") || I18n.tr("Scales the picture and limits the frame rate")
                            checked: root.tools.includes("gamescope")
                            enabled: checked || (root.launchTools !== null && root.toolProblem("gamescope") === "")
                            onToggled: on => root.setTool("gamescope", on)
                        }
                        SettingsToggleRow {
                            iconName: "mouse"
                            text: I18n.tr("Enable force grab cursor")
                            description: I18n.tr("Always use relative mouse mode")
                            checked: root.hasGsFlag("--force-grab-cursor")
                            onToggled: on => root.setGsFlag("--force-grab-cursor", on)
                        }
                        SettingsToggleRow {
                            iconName: "hdr_on"
                            text: I18n.tr("Enable HDR")
                            description: I18n.tr("Ask gamescope to enable HDR output")
                            checked: root.hasGsFlag("--hdr-enabled")
                            onToggled: on => root.setGsFlag("--hdr-enabled", on)
                        }
                        SettingsToggleRow {
                            iconName: "sync_alt"
                            text: I18n.tr("Enable adaptive sync (VRR)")
                            description: I18n.tr("Enable variable refresh rate when supported")
                            checked: root.hasGsFlag("--adaptive-sync")
                            onToggled: on => root.setGsFlag("--adaptive-sync", on)
                        }
                    }

                    EnvField {
                        id: gamescopeField
                        icon: "tune"
                        label: I18n.tr("Additional options")
                        placeholderText: "-f -W 1920 -H 1080 -r 120"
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
                        size: 18
                        tint: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: !Gamepad.hinting
                        height: 20
                        width: envCancelHintTxt.implicitWidth + 10
                        radius: 6
                        color: Theme.withAlpha(Theme.surfaceText, 0.12)
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            id: envCancelHintTxt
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
                color: Theme.primary
                border.width: visualFocus ? 2 : 0
                border.color: Theme.focusRingColor
                onClicked: root.submit()

                Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                StateLayer { control: saveBtn; stateColor: Theme.onPrimary }

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    DIcon {
                        name: "save"
                        size: 18
                        color: Theme.onPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: I18n.tr("Save")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.onPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PadButton {
                        visible: Gamepad.hinting
                        button: "settings"
                        size: 18
                        tint: Theme.onPrimary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        visible: !Gamepad.hinting
                        height: 20
                        width: envSaveHintTxt.implicitWidth + 10
                        radius: 6
                        color: Theme.withAlpha(Theme.onPrimary, 0.2)
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            id: envSaveHintTxt
                            anchors.centerIn: parent
                            text: "Ctrl+S"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.onPrimary
                        }
                    }
                }
            }
        }
    }

    actions: []
}
