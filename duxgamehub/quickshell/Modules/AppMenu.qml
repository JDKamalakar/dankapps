pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// The app's menu, which slides over any page: where to go and what to do with the window.
FocusScope {
    id: root

    required property var hostWindow
    signal addRequested(string platform)
    signal installRequested()
    signal importRequested()
    property bool opened: false
    // What had the focus before, which gets it back when nothing was chosen.
    property Item returnFocus: null
    // Opened or moved by keys or a gamepad, which the row's ring marks.
    property bool keyed: false
    readonly property bool metadataBusy: Downloads.working.some(d => ["artwork", "metadata", "sizes", "achievements", "hltb", "ratings", "tunes"].includes(d?.kind))
    property bool _reopenAfterCancel: false
    property int _confirmIndex: -1
    property bool fetchPickerOpen: false
    property int fetchPickerIndex: 0
    property bool addPickerOpen: false
    property int addPickerIndex: 0
    readonly property var addOptions: [
        { "action": "linux", "icon": "terminal", "label": I18n.tr("Linux game"), "desc": I18n.tr("Add a native Linux executable or script to your library."), "color": "#ffb74d" },
        { "action": "windows", "icon": "desktop_windows", "label": I18n.tr("Windows game"), "desc": I18n.tr("Add a Windows game to run with Wine or Proton."), "color": "#5c9ce6" },
        { "action": "installer", "icon": "install_desktop", "label": I18n.tr("Game installer"), "desc": I18n.tr("Run a Windows or Linux setup installer in a managed prefix."), "color": "#4db6ac" },
        { "action": "import", "icon": "create_new_folder", "label": I18n.tr("Import games"), "desc": I18n.tr("Scan and import existing games from a folder."), "color": "#ba68c8" }
    ]
    readonly property var fetchWorkers: [
        { "kind": "", "icon": "sync", "label": I18n.tr("All metadata"), "desc": I18n.tr("Run every metadata worker across your library."), "color": "#5c9ce6" },
        { "kind": "metadata", "icon": "description", "label": I18n.tr("Descriptions"), "desc": I18n.tr("Fetch game summaries, developers, publishers & genres."), "color": "#7c83f7" },
        { "kind": "sizes", "icon": "storage", "label": I18n.tr("Sizes"), "desc": I18n.tr("Read disk sizes for installed games and required storage."), "color": "#4db6ac" },
        { "kind": "achievements", "icon": "emoji_events", "label": I18n.tr("Achievements"), "desc": I18n.tr("Sync achievement lists and unlocked progress."), "color": "#ffb74d" },
        { "kind": "hltb", "icon": "schedule", "label": I18n.tr("HowLongToBeat"), "desc": I18n.tr("Fetch Main Story, Main+Extra, and Completionist times."), "color": "#f06292" },
        { "kind": "ratings", "icon": "star", "label": I18n.tr("Ratings"), "desc": I18n.tr("Update review scores and age ratings."), "color": "#ffd54f" },
        { "kind": "tunes", "icon": "music_note", "label": I18n.tr("Tunes"), "desc": I18n.tr("Download game theme music for carousel & detail views."), "color": "#ba68c8" }
    ]
    readonly property var entries: [
        {
            "key": "library",
            "icon": "stadia_controller",
            "label": I18n.tr("Library"),
            "here": hostWindow.onLibrary
        },
        {
            "key": "settings",
            "icon": "settings",
            "label": I18n.tr("Settings"),
            "here": hostWindow.settingsOpen
        },
        {
            "key": "updateData",
            "icon": "sync",
            "label": I18n.tr("Update game data")
        },
        {
            "key": "addGame",
            "icon": "add",
            "label": I18n.tr("Add game")
        },
        {
            "key": "fullscreen",
            "icon": hostWindow.fullscreen ? "desktop_windows" : "fullscreen",
            "label": hostWindow.fullscreen ? I18n.tr("Switch to desktop") : I18n.tr("Fullscreen")
        },
        {
            "key": "screensaver",
            "icon": "bedtime",
            "label": I18n.tr("Start screensaver")
        },
        {
            "key": "lock",
            "icon": "lock",
            "label": I18n.tr("Lock")
        },
        {
            "key": "restart",
            "icon": "restart_alt",
            "label": I18n.tr("Restart")
        },
        {
            "key": "poweroff",
            "icon": "power_settings_new",
            "label": I18n.tr("Turn off")
        },
        {
            "key": "quit",
            "icon": "close",
            "label": I18n.tr("Close DUX Game Hub")
        }
    ]

    // Where to go stands at the top, what to do with the app at the bottom.
    readonly property int places: 1
    property int current: 0

    function open() {
        returnFocus = Window.activeFocusItem;
        current = Math.max(0, entries.findIndex(entry => entry.here === true));
        keyed = Gamepad.inUse || returnFocus?.visualFocus === true;
        opened = true;
        SoundService.playEnterDetails();
        keys.forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
    }

    function close() {
        if (!opened)
            return;
        opened = false;
        SoundService.playExitDetails();
        if (returnFocus?.visible)
            returnFocus.forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
        else
            hostWindow.focusContent();
        returnFocus = null;
    }

    function openFetchPicker() {
        if (root.metadataBusy)
            return;
        _confirmIndex = current;
        _reopenAfterCancel = true;
        opened = false;
        fetchPickerIndex = 0;
        fetchPickerOpen = true;
        SoundService.playEnterDetails();
    }

    function closeFetchPicker() {
        if (!fetchPickerOpen)
            return;
        fetchPickerOpen = false;
        SoundService.playExitDetails();
        if (_reopenAfterCancel) {
            _reopenAfterCancel = false;
            if (_confirmIndex >= 0)
                current = _confirmIndex;
            keyed = true;
            opened = true;
            keys.forceActiveFocus(Qt.TabFocusReason);
        }
    }

    function runFetchWorker(kind, label) {
        _reopenAfterCancel = false;
        fetchPickerOpen = false;
        if (root.metadataBusy)
            return;
        returnFocus = null;
        opened = false;
        Games.metadataRefreshStarted();
        const params = kind !== "" ? { "kind": kind } : {};
        Backend.call("games.enrichAll", params, () => {
            ToastService.showInfo(kind !== "" ? I18n.tr("Fetching %1…").arg(label) : I18n.tr("Updating game metadata & sizes…"));
        });
    }

    function openAddPicker() {
        _confirmIndex = current;
        _reopenAfterCancel = true;
        opened = false;
        addPickerIndex = 0;
        addPickerOpen = true;
        SoundService.playEnterDetails();
    }

    function closeAddPicker() {
        if (!addPickerOpen)
            return;
        addPickerOpen = false;
        SoundService.playExitDetails();
        if (_reopenAfterCancel) {
            _reopenAfterCancel = false;
            if (_confirmIndex >= 0)
                current = _confirmIndex;
            keyed = true;
            opened = true;
            keys.forceActiveFocus(Qt.TabFocusReason);
        }
    }

    function runAddOption(action) {
        _reopenAfterCancel = false;
        addPickerOpen = false;
        returnFocus = null;
        opened = false;
        switch (action) {
        case "linux":
            root.addRequested("");
            break;
        case "windows":
            root.addRequested("windows");
            break;
        case "installer":
            root.installRequested();
            break;
        case "import":
            root.importRequested();
            break;
        }
    }

    // The gamepad reaches nothing else while the menu is open.
    function handle(action) {
        keyed = true;
        if (confirmDialog.opened) {
            if (action === "back" || action === "more")
                confirmDialog.close();
            return;
        }
        if (addPickerOpen) {
            switch (action) {
            case "up":
            case "down": {
                const next = Math.max(0, Math.min(addOptions.length - 1, addPickerIndex + (action === "down" ? 1 : -1)));
                if (next !== addPickerIndex) {
                    addPickerIndex = next;
                    SoundService.playNav();
                }
                return;
            }
            case "accept": {
                const opt = addOptions[addPickerIndex];
                if (opt)
                    runAddOption(opt.action);
                return;
            }
            case "back":
            case "more":
                closeAddPicker();
                return;
            }
            return;
        }
        if (fetchPickerOpen) {
            switch (action) {
            case "up":
            case "down": {
                const next = Math.max(0, Math.min(fetchWorkers.length - 1, fetchPickerIndex + (action === "down" ? 1 : -1)));
                if (next !== fetchPickerIndex) {
                    fetchPickerIndex = next;
                    SoundService.playNav();
                }
                return;
            }
            case "accept": {
                const w = fetchWorkers[fetchPickerIndex];
                if (w)
                    runFetchWorker(w.kind, w.label);
                return;
            }
            case "back":
            case "more":
                closeFetchPicker();
                return;
            }
            return;
        }
        switch (action) {
        case "up":
        case "down": {
            const next = Math.max(-1, Math.min(entries.length - 1, current + (action === "down" ? 1 : -1)));
            if (next !== current) {
                current = next;
                SoundService.playNav();
            }
            return;
        }
        case "accept":
            if (current === -1) {
                close();
                hostWindow.openSettings(11);
            } else {
                run(entries[current].key);
            }
            return;
        case "menu":
            // Y: Start screensaver (pending — bind & hint only for now)
            return;
        case "settings":
            run("settings");
            return;
        case "play":
            run("fullscreen");
            return;
        case "next":
            if (!root.metadataBusy)
                run("updateData");
            return;
        case "nextGroup":
            if (!root.metadataBusy)
                openFetchPicker();
            return;
        case "back":
        case "more":
            close();
            return;
        }
    }

    function toggle() {
        if (opened)
            close();
        else
            open();
    }

    function run(key) {
        if (key === "updateData" && root.metadataBusy)
            return;
        if (key === "addGame") {
            openAddPicker();
            return;
        }
        if (key === "restart" || key === "poweroff" || key === "quit") {
            _confirmIndex = current;
            _reopenAfterCancel = true;
            opened = false;
            SoundService.playExitDetails();
            confirmDialog.ask(key);
            return;
        }
        const stays = key === "fullscreen" || entries.some(entry => entry.key === key && entry.here === true);
        if (!stays)
            returnFocus = null;
        close();
        switch (key) {
        case "library":
            if (!hostWindow.onLibrary)
                hostWindow.showLibrary();
            break;
        case "settings":
            if (hostWindow.fullscreen) {
                if (typeof hostWindow.leaveHomeIfActive === "function")
                    hostWindow.leaveHomeIfActive();
                hostWindow.openFullscreenSettings();
            } else if (!hostWindow.settingsOpen)
                hostWindow.openSettings(0);
            break;
        case "updateData":
            Games.metadataRefreshStarted();
            Backend.call("games.enrichAll", {}, () => {
                ToastService.showInfo(I18n.tr("Updating game metadata & sizes…"));
            });
            break;
        case "fullscreen":
            hostWindow.gaveWay = false;
            hostWindow.fullscreen = !hostWindow.fullscreen;
            break;
        case "screensaver":
            Quickshell.execDetached(["sh", "-c", "xdg-screensaver activate || loginctl lock-session"]);
            break;
        case "lock":
            Quickshell.execDetached(["loginctl", "lock-session"]);
            break;
        }
    }

    function executeConfirmed(key) {
        _reopenAfterCancel = false;
        returnFocus = null;
        opened = false;
        switch (key) {
        case "restart":
            Quickshell.execDetached(["systemctl", "reboot"]);
            break;
        case "poweroff":
            Quickshell.execDetached(["systemctl", "poweroff"]);
            break;
        case "quit":
            hostWindow.closed();
            break;
        }
    }

    anchors.fill: parent
    z: 50
    visible: opened || panel.x > -panel.width || fetchPickerOpen || addPickerOpen
    // Every key stays here: the page underneath gets none until the menu closes.
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape)
            close();
        event.accepted = true;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrimColor
        opacity: root.opened ? 0.4 : 0

        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveFastEffects
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onClicked: root.close()
            onWheel: wheel => wheel.accepted = true
        }
    }

    Rectangle {
        id: panel

        x: root.opened ? 0 : -width
        width: Theme.sidebarWidth + Theme.spacingL * 2
        height: parent.height
        topRightRadius: root.hostWindow.fullscreen ? (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) : Theme.cornerRadiusXL
        bottomRightRadius: root.hostWindow.fullscreen ? (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) : Theme.cornerRadiusXL
        color: Theme.withAlpha(Theme.hostSurface, root.hostWindow.fullscreen ? ((SettingsData.fsUiTransparency ?? 66) / 100) : 0.72)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.35)

        Behavior on x {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveFastEffects
                easing.type: Easing.OutCubic
            }
        }

        // Clicks and scrolling on the panel stay on it.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => wheel.accepted = true
        }

        // Profile banner card (aligned seamlessly over top-left in fullscreen too)
        Rectangle {
            id: profileBannerCard
            visible: true
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingM
            anchors.topMargin: Theme.spacingM
            height: root.hostWindow.fullscreen ? 84 : 70
            topLeftRadius: height / 2
            bottomLeftRadius: height / 2
            topRightRadius: root.hostWindow.fullscreen ? (SettingsData.fsCornerRadius ?? Theme.cornerRadiusM) : Theme.cornerRadiusM
            bottomRightRadius: topRightRadius
            clip: true
            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
            border.width: (root.current === -1 && keys.activeFocus && root.keyed) ? Theme.currentRingWidth : 1
            border.color: (root.current === -1 && keys.activeFocus && root.keyed) ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.4)

            ClippingRectangle {
                anchors.fill: parent
                topLeftRadius: parent.topLeftRadius
                bottomLeftRadius: parent.bottomLeftRadius
                topRightRadius: parent.topRightRadius
                bottomRightRadius: parent.bottomRightRadius
                color: "transparent"

                Image {
                    anchors.fill: parent
                    source: {
                        const b = SettingsData.profileBanner || "01.png";
                        return (b.startsWith("/") || b.startsWith("file://")) ? Paths.fileUrl(b) : Qt.resolvedUrl("../Assets/profile/" + b);
                    }
                    fillMode: Image.PreserveAspectCrop
                    opacity: 0.72
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.withAlpha("#000000", 0.55) }
                        GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.18) }
                    }
                }
            }

            Row {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: Theme.spacingM
                spacing: Theme.spacingS

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56
                    height: 56
                    radius: 28
                    color: Theme.surfaceContainerHighest
                    clip: true
                    border.width: 2
                    border.color: Theme.withAlpha("#ffffff", 0.35)

                    Image {
                        anchors.fill: parent
                        source: {
                            const a = SettingsData.profileAvatar || "01.png";
                            return (a.startsWith("/") || a.startsWith("file://")) ? Paths.fileUrl(a) : Qt.resolvedUrl("../Assets/avatar/" + a);
                        }
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    StyledText {
                        text: SettingsData.profileName || I18n.tr("Player")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Bold
                        color: "#ffffff"
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: (SettingsData.profileBadge || "PRO") !== ""
                        width: badgeLbl.implicitWidth + 10
                        height: 16
                        radius: 4
                        color: Theme.withAlpha("#000000", 0.48)

                        StyledText {
                            id: badgeLbl
                            anchors.centerIn: parent
                            text: SettingsData.profileBadge || "PRO"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: "#e8e8e8"
                        }
                    }
                }
            }

            MouseArea {
                id: profileCardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.close();
                    root.hostWindow.openSettings(11);
                }
            }
        }

        Item {
            id: keys

            focus: true
            Accessible.role: Accessible.MenuBar
            Keys.onUpPressed: root.handle("up")
            Keys.onDownPressed: root.handle("down")
            Keys.onReturnPressed: root.handle("accept")
            Keys.onEnterPressed: root.handle("accept")
            Keys.onTabPressed: root.handle("down")
            Keys.onBacktabPressed: root.handle("up")
        }

        Column {
            anchors.top: profileBannerCard.visible ? profileBannerCard.bottom : parent.top
            anchors.topMargin: profileBannerCard.visible ? Theme.spacingXL : 112
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingL
            spacing: Theme.groupedListGap ?? 6

            Repeater {
                model: root.entries.length

                MenuEntry {
                    count: root.entries.length
                }
            }
        }

        Row {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.spacingL + Gamepad.bottomInset
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingL
            visible: Gamepad.hinting

            Row {
                spacing: Theme.spacingXS
                PadButton {
                    button: "accept"
                    size: 20
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    text: I18n.tr("Select")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                spacing: Theme.spacingXS
                visible: Gamepad.hinting
                PadButton {
                    button: "back"
                    size: 20
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    text: I18n.tr("Close")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    Rectangle {
        id: fetchPickerBackdrop
        readonly property var activeWorker: root.fetchWorkers[root.fetchPickerIndex] ?? root.fetchWorkers[0]
        anchors.fill: parent
        visible: root.fetchPickerOpen
        color: Theme.withAlpha("#000000", (SettingsData.popupBackdropDim ?? 30) / 100)
        z: 60

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeFetchPicker()
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(720, parent.width - Theme.spacingXL * 2)
            height: 460
            radius: root.hostWindow.fullscreen ? (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) : Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.hostSurface, root.hostWindow.fullscreen ? ((SettingsData.fsUiTransparency ?? 66) / 100) : 0.92)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Row {
                anchors.fill: parent
                spacing: 0

                // Left panel: per-worker dynamic artwork preview
                Rectangle {
                    width: 260
                    height: parent.height
                    color: Theme.withAlpha(fetchPickerBackdrop.activeWorker.color, 0.16)

                    Behavior on color {
                        enabled: Theme.animationsEnabled
                        ColorAnimation { duration: 220 }
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.withAlpha(fetchPickerBackdrop.activeWorker.color, 0.28) }
                            GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.35) }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Theme.spacingXL * 2
                        spacing: Theme.spacingM

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 108
                            height: 108
                            radius: 54
                            color: Theme.withAlpha(fetchPickerBackdrop.activeWorker.color, 0.24)
                            border.width: 2
                            border.color: Theme.withAlpha(fetchPickerBackdrop.activeWorker.color, 0.65)

                            Behavior on color {
                                enabled: Theme.animationsEnabled
                                ColorAnimation { duration: 220 }
                            }

                            DIcon {
                                anchors.centerIn: parent
                                name: fetchPickerBackdrop.activeWorker.icon
                                size: 52
                                color: fetchPickerBackdrop.activeWorker.color
                            }
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: fetchPickerBackdrop.activeWorker.label
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            wrapMode: Text.WordWrap
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: fetchPickerBackdrop.activeWorker.desc
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                            lineHeight: 1.25
                        }
                    }
                }

                // Right panel: worker list buttons
                Item {
                    width: parent.width - 260
                    height: parent.height

                    Column {
                        id: fetchPickerCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: Theme.spacingL
                        spacing: Theme.groupedListGap ?? 6

                        StyledText {
                            text: I18n.tr("Update library metadata")
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            bottomPadding: Theme.spacingS
                        }

                        Repeater {
                            model: root.fetchWorkers

                            DNavListItem {
                                required property var modelData
                                required property int index

                                width: fetchPickerCol.width
                                firstInGroup: index === 0 || root.fetchPickerIndex === index
                                lastInGroup: index === root.fetchWorkers.length - 1 || root.fetchPickerIndex === index
                                isSelected: false
                                iconName: modelData.icon
                                title: modelData.label
                                onClicked: root.runFetchWorker(modelData.kind, modelData.label)

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        root.keyed = false;
                                        root.fetchPickerIndex = index;
                                    }
                                    onClicked: root.runFetchWorker(modelData.kind, modelData.label)
                                }

                                Behavior on topLeftRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on topRightRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on bottomLeftRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on bottomRightRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -1
                                    color: (root.fetchPickerIndex === index && root.keyed) ? Theme.withAlpha(Theme.primary, 0.14) : "transparent"
                                    topLeftRadius: parent.topLeftRadius
                                    topRightRadius: parent.topRightRadius
                                    bottomLeftRadius: parent.bottomLeftRadius
                                    bottomRightRadius: parent.bottomRightRadius
                                    border.width: Theme.currentRingWidth
                                    border.color: Theme.focusRingColor
                                    opacity: (root.fetchPickerIndex === index && root.keyed) ? 1 : 0
                                    z: 2

                                    Behavior on opacity {
                                        enabled: Theme.animationsEnabled
                                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL
                        visible: Gamepad.hinting

                        Row {
                            spacing: Theme.spacingXS
                            PadButton { button: "accept"; size: 20; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: I18n.tr("Run"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Row {
                            spacing: Theme.spacingXS
                            PadButton { button: "back"; size: 20; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: I18n.tr("Back"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: addPickerBackdrop
        readonly property var activeOpt: root.addOptions[root.addPickerIndex] ?? root.addOptions[0]
        anchors.fill: parent
        visible: root.addPickerOpen
        color: Theme.withAlpha("#000000", (SettingsData.popupBackdropDim ?? 30) / 100)
        z: 60

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeAddPicker()
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(720, parent.width - Theme.spacingXL * 2)
            height: 400
            radius: root.hostWindow.fullscreen ? (SettingsData.fsCornerRadius ?? Theme.cornerRadiusXL) : Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.hostSurface, root.hostWindow.fullscreen ? ((SettingsData.fsUiTransparency ?? 66) / 100) : 0.92)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Row {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    width: 260
                    height: parent.height
                    color: Theme.withAlpha(addPickerBackdrop.activeOpt.color, 0.16)

                    Behavior on color {
                        enabled: Theme.animationsEnabled
                        ColorAnimation { duration: 220 }
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.withAlpha(addPickerBackdrop.activeOpt.color, 0.28) }
                            GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.35) }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Theme.spacingXL * 2
                        spacing: Theme.spacingM

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 108
                            height: 108
                            radius: 54
                            color: Theme.withAlpha(addPickerBackdrop.activeOpt.color, 0.24)
                            border.width: 2
                            border.color: Theme.withAlpha(addPickerBackdrop.activeOpt.color, 0.65)

                            Behavior on color {
                                enabled: Theme.animationsEnabled
                                ColorAnimation { duration: 220 }
                            }

                            DIcon {
                                anchors.centerIn: parent
                                name: addPickerBackdrop.activeOpt.icon
                                size: 52
                                color: addPickerBackdrop.activeOpt.color
                            }
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: addPickerBackdrop.activeOpt.label
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            wrapMode: Text.WordWrap
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: addPickerBackdrop.activeOpt.desc
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.WordWrap
                            lineHeight: 1.25
                        }
                    }
                }

                Item {
                    width: parent.width - 260
                    height: parent.height

                    Column {
                        id: addPickerCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: Theme.spacingL
                        spacing: Theme.groupedListGap ?? 6

                        StyledText {
                            text: I18n.tr("Add game")
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            bottomPadding: Theme.spacingS
                        }

                        Repeater {
                            model: root.addOptions

                            DNavListItem {
                                required property var modelData
                                required property int index

                                width: addPickerCol.width
                                firstInGroup: index === 0 || root.addPickerIndex === index
                                lastInGroup: index === root.addOptions.length - 1 || root.addPickerIndex === index
                                isSelected: false
                                iconName: modelData.icon
                                title: modelData.label
                                onClicked: root.runAddOption(modelData.action)

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        root.keyed = false;
                                        root.addPickerIndex = index;
                                    }
                                    onClicked: root.runAddOption(modelData.action)
                                }

                                Behavior on topLeftRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on topRightRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on bottomLeftRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on bottomRightRadius {
                                    enabled: Theme.animationsEnabled
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -1
                                    color: (root.addPickerIndex === index && root.keyed) ? Theme.withAlpha(Theme.primary, 0.14) : "transparent"
                                    topLeftRadius: parent.topLeftRadius
                                    topRightRadius: parent.topRightRadius
                                    bottomLeftRadius: parent.bottomLeftRadius
                                    bottomRightRadius: parent.bottomRightRadius
                                    border.width: Theme.currentRingWidth
                                    border.color: Theme.focusRingColor
                                    opacity: (root.addPickerIndex === index && root.keyed) ? 1 : 0
                                    z: 2

                                    Behavior on opacity {
                                        enabled: Theme.animationsEnabled
                                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL
                        visible: Gamepad.hinting

                        Row {
                            spacing: Theme.spacingXS
                            PadButton { button: "accept"; size: 20; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: I18n.tr("Select"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Row {
                            spacing: Theme.spacingXS
                            PadButton { button: "back"; size: 20; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: I18n.tr("Back"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
    }

    ConfirmDialog {
        id: confirmDialog

        property string pendingAction: ""

        function ask(action) {
            pendingAction = action;
            open();
        }

        title: pendingAction === "restart" ? I18n.tr("Restart system?") : pendingAction === "poweroff" ? I18n.tr("Turn off system?") : I18n.tr("Close DUX Game Hub?")
        message: pendingAction === "restart" ? I18n.tr("Any unsaved progress in running apps or games will be lost.") : pendingAction === "poweroff" ? I18n.tr("Your system will shut down. Any unsaved progress will be lost.") : I18n.tr("Are you sure you want to close DUX Game Hub?")
        confirmText: pendingAction === "restart" ? I18n.tr("Restart") : pendingAction === "poweroff" ? I18n.tr("Turn off") : I18n.tr("Close")
        danger: true
        onConfirmed: root.executeConfirmed(pendingAction)
        onClosed: {
            if (root._reopenAfterCancel) {
                root._reopenAfterCancel = false;
                if (root._confirmIndex >= 0)
                    root.current = root._confirmIndex;
                root.keyed = true;
                root.opened = true;
                SoundService.playEnterDetails();
                keys.forceActiveFocus(Qt.TabFocusReason);
            }
        }
    }

    component MenuEntry: DNavListItem {
        id: item

        required property int index
        property int first: 0
        property int count: 1
        readonly property int at: first + index
        readonly property var entry: root.entries[at] ?? {}
        readonly property bool isDisabled: entry.key === "updateData" && root.metadataBusy

        width: parent?.width ?? 0
        readonly property bool isActiveHere: entry.here === true
        readonly property bool padFocused: root.current === item.at && keys.activeFocus && root.keyed
        firstInGroup: index === 0 || padFocused || isActiveHere || itemHover.hovered
        lastInGroup: index === count - 1 || padFocused || isActiveHere || itemHover.hovered
        // Avoid DNavListItem's dark accentOnSelectedContainer text color on dark backgrounds.
        isSelected: false
        enabled: !isDisabled
        opacity: isDisabled ? 0.45 : 1.0
        focusPolicy: Qt.NoFocus
        iconName: entry.icon ?? ""
        title: entry.label ?? ""
        accent: (entry.key === "quit" || entry.key === "poweroff") ? "red" : ""
        onClicked: root.run(entry.key)

        HoverHandler {
            id: itemHover
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: Gamepad.hinting && (item.entry.key === "fullscreen" || item.entry.key === "screensaver" || item.entry.key === "updateData")
            z: 3

            PadButton {
                visible: item.entry.key === "fullscreen"
                button: "play"
                size: 20
            }
            PadButton {
                visible: item.entry.key === "screensaver"
                button: "menu"
                size: 20
            }
            PadButton {
                visible: item.entry.key === "updateData"
                button: "next"
                size: 20
            }
            PadButton {
                visible: item.entry.key === "updateData"
                button: "nextGroup"
                size: 20
            }
        }

        MouseArea {
            anchors.fill: parent
            visible: item.entry.key === "updateData" && !item.isDisabled
            acceptedButtons: Qt.LeftButton
            pressAndHoldInterval: 500
            onClicked: root.run("updateData")
            onPressAndHold: root.openFetchPicker()
        }

        Rectangle {
            anchors.fill: parent
            topLeftRadius: item.topLeftRadius
            topRightRadius: item.topRightRadius
            bottomLeftRadius: item.bottomLeftRadius
            bottomRightRadius: item.bottomRightRadius
            color: item.entry.here === true ? Theme.withAlpha(Theme.primary, 0.14) : "transparent"
            z: 0
        }

        Behavior on topLeftRadius {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        Behavior on topRightRadius {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        Behavior on bottomLeftRadius {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        Behavior on bottomRightRadius {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            color: item.padFocused ? Theme.withAlpha(Theme.primary, 0.14) : "transparent"
            topLeftRadius: item.topLeftRadius
            topRightRadius: item.topRightRadius
            bottomLeftRadius: item.bottomLeftRadius
            bottomRightRadius: item.bottomRightRadius
            border.width: Theme.currentRingWidth
            border.color: Theme.focusRingColor
            opacity: item.padFocused ? 1 : 0
            z: 2

            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation {
                    duration: 150
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
