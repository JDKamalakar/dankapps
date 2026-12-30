import QtQuick
import QtQuick.Controls
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// Right-click / options menu for a game card, styled to match the fullscreen Sort card.
Popup {
    id: root

    property string gameId: ""
    property string shownId: ""
    property int cursorIndex: 0
    property bool inCollections: false
    property int savedMainCursor: 0
    property var _localCols: null
    readonly property var game: Games.find(gameId)

    onGameIdChanged: _localCols = null
    onGameChanged: _localCols = null

    function _isInLocal(col) {
        if (_localCols !== null)
            return _localCols.indexOf(col) >= 0;
        return Games.isIn(root.game, col);
    }

    function _toggleLocal(col) {
        const g = root.game;
        if (!g) return;
        const base = _localCols !== null ? _localCols.slice() : ((g.collections ?? []).slice());
        const idx = base.indexOf(col);
        if (idx >= 0) base.splice(idx, 1);
        else base.push(col);
        _localCols = base;
        Qt.callLater(() => Games.toggleCollection(g, col));
    }
    readonly property bool running: Games.isRunning(gameId)
    property rect art

    signal openRequested(string id)
    signal editRequested(var game)
    signal envEditRequested(var game)
    signal artworkRequested(var game)
    signal removeRequested(var game)
    signal componentsRequested(var game)
    signal collectionRequested(var game)
    signal savesRequested(var game)
    signal prefixDeletionRequested(var game)
    signal markNonGameRequested(var game)

    padding: Theme.spacingS
    width: 248
    height: contentItem.implicitHeight + padding * 2
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    Behavior on height { enabled: Theme.animationsEnabled && root.visible; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120; easing.type: Easing.OutCubic }
    }

    background: Rectangle {
        radius: SettingsData.fsCornerRadius ?? (Theme.groupedListOuterRadius ?? 20)
        color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.88, (SettingsData.fsUiTransparency ?? 65) / 100))
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.72)
    }

    function showBeside(target, rect) {
        gameId = target.id;
        art = rect;
        place();
        open();
    }

    function place() {
        const gap = Theme.spacingL;
        const right = parent.width - Theme.spacingM;
        const bottom = parent.height - Gamepad.bottomInset - Theme.spacingM;
        const after = art.x + art.width + gap;
        const before = art.x - gap - width;
        const fitsAfter = after + width <= right;
        const fitsBefore = before >= Theme.spacingM;
        const atX = (I18n.isRtl && fitsBefore) || !fitsAfter ? before : after;
        // Keep a fixed gap anchor beside the cover (clamping only when needed to stay inside the viewport).
        x = Math.round(Math.max(Theme.spacingM, Math.min(atX, right - width)));
        y = Math.round(Math.max(Theme.spacingM, Math.min(art.y, bottom - height)));
    }

    onOpened: {
        inCollections = false;
        cursorIndex = 0;
        place();
        contentItem.forceActiveFocus();
        SoundService.playEnterDetails();
    }
    onClosed: {
        inCollections = false;
        SoundService.playExitDetails();
    }
    onHeightChanged: {
        if (visible)
            place();
    }

    function openCollectionsSubmenu() {
        savedMainCursor = cursorIndex;
        inCollections = true;
        cursorIndex = 0;
        menuSwitchAnim.restart();
        SoundService.playNav();
    }

    function closeCollectionsSubmenu() {
        inCollections = false;
        cursorIndex = Math.max(0, Math.min(savedMainCursor, actionItems.length - 1));
        menuSwitchAnim.restart();
        SoundService.playNav();
    }

    readonly property var visibleItems: inCollections ? collectionItems : actionItems

    function stepCursor(delta) {
        const items = visibleItems;
        if (!items || items.length === 0) return;
        let next = cursorIndex;
        for (let i = 0; i < items.length; i++) {
            next = (next + delta + items.length) % items.length;
            if (items[next].enabled !== false) {
                cursorIndex = next;
                SoundService.playNav();
                return;
            }
        }
    }

    function activateCursor() {
        const item = visibleItems[cursorIndex];
        if (!item || item.enabled === false) return;
        if (item.keepOpen) {
            if (item.run) item.run();
            return;
        }
        const fn = item.run;
        root.close();
        if (fn) fn();
    }

    readonly property var collectionItems: {
        const g = root.game;
        const list = [];
        for (const c of Games.allCollections) {
            const inCol = root._isInLocal(c);
            list.push({
                "icon": SettingsData.collectionIcon(c),
                "text": c,
                "enabled": true,
                "danger": false,
                "filled": inCol,
                "checked": inCol,
                "isToggle": true,
                "shortcut": "",
                "keepOpen": true,
                "run": () => { root._toggleLocal(c); SoundService.playActivate(); }
            });
        }
        const customs = Games.collections.filter(c => !Games.isPresetCollection(c));
        for (const c of customs) {
            list.push({
                "icon": "delete",
                "text": I18n.tr("Delete \"%1\"").arg(c),
                "enabled": true,
                "danger": true,
                "filled": false,
                "checked": false,
                "shortcut": "",
                "keepOpen": true,
                "run": () => { Games.deleteCollection(c); SoundService.playActivate(); }
            });
        }
        list.push({
            "icon": "add",
            "text": I18n.tr("New collection"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "checked": false,
            "shortcut": "",
            "keepOpen": false,
            "run": () => { if (g) root.collectionRequested(g); }
        });
        list.push({
            "icon": "arrow_back",
            "text": I18n.tr("Back"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "checked": false,
            "shortcut": "",
            "keepOpen": true,
            "run": () => root.closeCollectionsSubmenu()
        });
        return list;
    }

    readonly property CollectionsMenu collections: CollectionsMenu {
        parent: root.parent
        game: root.game
        onNewRequested: game => root.collectionRequested(game)
    }

    readonly property DMenu tools: DMenu {
        parent: root.parent
        MenuAction {
            enabled: !root.running
            iconName: "terminal"
            text: I18n.tr("Run a file")
            onClicked: { const g = root.game; root.close(); if (g) Games.pickTool(g); }
        }
        MenuAction {
            enabled: !root.running
            iconName: "tune"
            text: I18n.tr("Wine settings (winecfg)")
            onClicked: { const g = root.game; root.close(); if (g) Games.runTool(g); }
        }
        MenuAction {
            enabled: !root.running
            iconName: "extension"
            text: I18n.tr("Components (winetricks)")
            onClicked: { const g = root.game; root.close(); if (g) root.componentsRequested(g); }
        }
        MenuAction {
            enabled: root.game?.hasPrefix === true
            iconName: "folder_open"
            text: I18n.tr("Open prefix folder")
            onClicked: { const g = root.game; root.close(); if (g) Qt.openUrlExternally(Paths.fileUrl(g.prefix)); }
        }
    }

    readonly property var actionItems: {
        const g = root.game;
        if (!g) return [];
        const items = [];
        if (g.gone && !root.running) {
            items.push({
                "icon": "download",
                "text": I18n.tr("Install"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => Games.install(g)
            });
        } else {
            items.push({
                "icon": root.running ? "stop" : "play_arrow",
                "text": !root.running ? I18n.tr("Play") : Games.isStopping(root.gameId) ? I18n.tr("Stopping…") : Games.canForce(root.gameId) ? I18n.tr("Force stop") : I18n.tr("Stop"),
                "enabled": !Games.isStopping(root.gameId),
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => Games.toggle(g)
            });
        }
        if (Gamepad.inUse || root.gameId !== root.shownId) {
            items.push({
                "icon": "info",
                "text": I18n.tr("Details"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => root.openRequested(g.id)
            });
        }
        items.push({
            "icon": "favorite",
            "text": g.favorite ? I18n.tr("Remove from favorites") : I18n.tr("Add to favorites"),
            "enabled": true,
            "danger": false,
            "filled": g.favorite === true,
            "shortcut": "",
            "run": () => Games.setFavorite(g, !g.favorite)
        });
        items.push({
            "icon": "collections_bookmark",
            "text": I18n.tr("Collections"),
            "enabled": true,
            "danger": false,
            "filled": (g.collections?.length ?? 0) > 0,
            "shortcut": "›",
            "keepOpen": true,
            "run": () => root.openCollectionsSubmenu()
        });
        if (!g.gone) {
            items.push({
                "icon": "tv_options_input_settings",
                "text": I18n.tr("Edit environment"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => root.envEditRequested(g)
            });
        }
        items.push({
            "icon": "refresh",
            "text": I18n.tr("Refresh metadata"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "shortcut": "",
            "run": () => Games.refreshMetadata(g)
        });
        items.push({
            "icon": "edit",
            "text": I18n.tr("Edit metadata"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "shortcut": Gamepad.inUse ? "" : "F2",
            "run": () => root.editRequested(g)
        });
        if (!g.launcher) {
            items.push({
                "icon": "save",
                "text": I18n.tr("Saves"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => root.savesRequested(g)
            });
            items.push({
                "icon": "folder_open",
                "text": I18n.tr("Open game folder"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => Qt.openUrlExternally(Paths.fileUrl(g.dir || g.exec.replace(/\/[^\/]*$/, "")))
            });
        }
        if (g.logs) {
            items.push({
                "icon": "description",
                "text": I18n.tr("Open logs"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "",
                "run": () => Qt.openUrlExternally(Paths.fileUrl(g.logs))
            });
        }
        if (Games.isWindows(g) && !g.launcher) {
            items.push({
                "icon": "build",
                "text": I18n.tr("Windows tools"),
                "enabled": true,
                "danger": false,
                "filled": false,
                "shortcut": "›",
                "run": () => root.tools.openAt(0, 0)
            });
        }
        items.push({
            "icon": g.hidden ? "visibility" : "visibility_off",
            "text": g.hidden ? I18n.tr("Unhide") : I18n.tr("Hide"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "shortcut": "",
            "run": () => Games.setHidden(g, !g.hidden)
        });
        items.push({
            "icon": "block",
            "text": I18n.tr("Mark as non-game"),
            "enabled": true,
            "danger": false,
            "filled": false,
            "shortcut": "",
            "run": () => root.markNonGameRequested(g)
        });
        if (!g.gone && g.launcher && !root.running) {
            items.push({
                "icon": "delete_forever",
                "text": I18n.tr("Uninstall"),
                "enabled": true,
                "danger": true,
                "filled": false,
                "shortcut": "",
                "run": () => root.removeRequested(g)
            });
        }
        if (!g.launcher) {
            items.push({
                "icon": "delete",
                "text": I18n.tr("Remove"),
                "enabled": !root.running,
                "danger": true,
                "filled": false,
                "shortcut": Gamepad.inUse ? "" : I18n.tr("Del"),
                "run": () => root.removeRequested(g)
            });
        }
        return items;
    }

    contentItem: Column {
        width: root.availableWidth
        spacing: Theme.groupedListGap ?? 4
        focus: true

        Keys.onUpPressed: event => { root.stepCursor(-1); event.accepted = true; }
        Keys.onDownPressed: event => { root.stepCursor(1); event.accepted = true; }
        Keys.onLeftPressed: event => {
            if (root.inCollections) {
                root.closeCollectionsSubmenu();
                event.accepted = true;
            }
        }
        Keys.onReturnPressed: event => { root.activateCursor(); event.accepted = true; }
        Keys.onSpacePressed: event => { root.activateCursor(); event.accepted = true; }
        Keys.onEscapePressed: event => {
            if (root.inCollections)
                root.closeCollectionsSubmenu();
            else
                root.close();
            event.accepted = true;
        }

        // Separate game name container with icon + smooth marquee scroll when title overflows
        Rectangle {
            id: menuTitleBox
            width: parent.width
            height: 38
            radius: Math.min(14, SettingsData.fsCornerRadius ?? 14)
            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)
            clip: true
            visible: !!(root.game?.name)

            DIcon {
                id: menuTitleIcon
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                name: root.inCollections ? "collections_bookmark" : "stadia_controller"
                size: 16
                color: Theme.primary
            }

            Item {
                id: menuTitleClip
                anchors.left: menuTitleIcon.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingM
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                clip: true

                readonly property bool overflows: menuTitleTxt.implicitWidth > width

                StyledText {
                    id: menuTitleTxt
                    y: (parent.height - height) / 2
                    x: 0
                    width: menuTitleClip.overflows ? implicitWidth : parent.width
                    text: root.game?.name ?? ""
                    font.pixelSize: Theme.fontSizeSmall + 1
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                    elide: Text.ElideNone
                    wrapMode: Text.NoWrap

                    SequentialAnimation on x {
                        running: root.visible && menuTitleClip.overflows
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: 0
                            to: -(menuTitleTxt.implicitWidth - menuTitleClip.width)
                            duration: Math.max(2500, menuTitleTxt.implicitWidth * 18)
                            easing.type: Easing.InOutSine
                        }
                        PauseAnimation { duration: 1200 }
                        NumberAnimation {
                            from: -(menuTitleTxt.implicitWidth - menuTitleClip.width)
                            to: 0
                            duration: Math.max(2000, menuTitleTxt.implicitWidth * 14)
                            easing.type: Easing.InOutSine
                        }
                        PauseAnimation { duration: 1200 }
                    }
                }
            }
        }

        Column {
            id: menuListWrap
            width: parent.width
            spacing: Theme.groupedListGap ?? 4
            transform: Translate { id: menuListShift; y: 0 }

            ParallelAnimation {
                id: menuSwitchAnim
                NumberAnimation { target: menuListWrap; property: "opacity"; from: 0.2; to: 1; duration: 160; easing.type: Easing.OutCubic }
                NumberAnimation { target: menuListShift; property: "y"; from: 6; to: 0; duration: 190; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: root.visibleItems

                Rectangle {
                    id: rowCard
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === root.visibleItems.length - 1
                    readonly property real outerR: Theme.groupedListOuterRadius ?? 14
                    readonly property real innerR: Theme.groupedListInnerRadius ?? 4
                    readonly property bool cursorOn: root.cursorIndex === index && modelData.enabled !== false
                    readonly property bool hovered: (rowMouse.containsMouse || cursorOn) && modelData.enabled !== false

                    width: parent.width
                    height: 36
                    topLeftRadius: (isFirst || hovered) ? outerR : innerR
                    topRightRadius: (isFirst || hovered) ? outerR : innerR
                    bottomLeftRadius: (isLast || hovered) ? outerR : innerR
                    bottomRightRadius: (isLast || hovered) ? outerR : innerR
                    color: hovered
                        ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.24) : Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha))
                        : (modelData.checked ? Theme.withAlpha(Theme.primary, 0.20) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.80))
                    border.width: (cursorOn && Gamepad.inUse) ? 1.5 : 0
                    border.color: (cursorOn && Gamepad.inUse) ? (modelData.danger ? Theme.error : Theme.focusRingColor) : "transparent"
                    opacity: modelData.enabled !== false ? 1 : 0.45

                    Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 130 } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingM
                        anchors.rightMargin: Theme.spacingM
                        spacing: Theme.spacingS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: rowCard.modelData.icon
                            filled: rowCard.modelData.filled || rowCard.hovered
                            size: 16
                            color: rowCard.modelData.danger ? Theme.error : (rowCard.hovered || rowCard.modelData.checked ? Theme.primary : Theme.surfaceVariantText)
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - 16 - Theme.spacingS * 2 - (rowCheck.visible ? 22 : shortcutTxt.implicitWidth))
                            text: rowCard.modelData.text
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: rowCard.hovered || rowCard.modelData.checked ? Font.DemiBold : Font.Normal
                            color: rowCard.modelData.danger ? Theme.error : (rowCard.hovered ? Theme.primary : Theme.surfaceText)
                            elide: Text.ElideRight
                        }

                        DIcon {
                            id: rowCheck
                            visible: rowCard.modelData.isToggle === true
                            anchors.verticalCenter: parent.verticalCenter
                            name: rowCard.modelData.checked ? "check_box" : "check_box_outline_blank"
                            filled: rowCard.modelData.checked === true
                            size: 18
                            color: rowCard.modelData.checked || rowCard.hovered ? Theme.primary : Theme.surfaceVariantText
                        }

                        StyledText {
                            id: shortcutTxt
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !rowCheck.visible && rowCard.modelData.shortcut !== ""
                            text: rowCard.modelData.shortcut
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.surfaceVariantText
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: rowCard.modelData.enabled !== false
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onEntered: root.cursorIndex = rowCard.index
                        onClicked: {
                            root.cursorIndex = rowCard.index;
                            root.activateCursor();
                        }
                    }
                }
            }
        }

        // Centered gamepad hints footer (matching Sort menu)
        Row {
            visible: Gamepad.hinting
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingM
            topPadding: Theme.spacingXS

            Row {
                spacing: 4
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    radius: 9
                    color: Theme.withAlpha(Theme.surfaceText, 0.14)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.surfaceText, 0.35)
                    StyledText {
                        anchors.centerIn: parent
                        text: "L"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                    }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Move")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                }
            }

            Row {
                spacing: Theme.spacingXS
                PadButton {
                    anchors.verticalCenter: parent.verticalCenter
                    button: "accept"
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Select")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                }
            }

            Row {
                spacing: Theme.spacingXS
                PadButton {
                    anchors.verticalCenter: parent.verticalCenter
                    button: "back"
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Close")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                }
            }
        }
    }
}
