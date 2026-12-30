pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// The search and grouped pill buttons above the library (matching DUX Gallery / Video).
Item {
    id: root

    required property var views
    required property var view
    // Empty for every game. Only there to choose while the library has both kinds.
    property string platform: ""
    property bool canChoosePlatform: false
    property alias searchText: search.text
    // How many games a search goes through.
    property int gameCount: 0
    // Whether the bar with the chosen game can show, which the button then shows and hides.
    property bool canShowDetails: false
    property bool detailsShown: false
    property bool isFullscreen: false
    property bool carouselMode: false
    readonly property bool fsStyle: root.isFullscreen || root.carouselMode
    property bool onHome: false
    property bool profilePreview: false
    property bool sidebarOpened: false
    readonly property var downloadsPopup: downloadsMenu.item
    // The space between the search and the buttons.
    readonly property real room: width - actions.width - searchGroup.x - searchGroup.width - Theme.spacingL * 2
    readonly property real middle: x + searchGroup.x + searchGroup.width + (width - actions.width - searchGroup.x - searchGroup.width) / 2

    readonly property real pillGap: Theme.groupedListGap ?? 4
    readonly property real pillHeight: Theme.fieldHeightLarge
    readonly property real outerR: pillHeight / 2
    readonly property real innerR: 6

    signal appMenuRequested
    signal detailsToggled
    signal leaveRequested
    signal searchEnded
    signal searchAccepted
    signal importRequested
    signal installRequested
    signal addRequested(string platform)
    signal platformChosen(string platform)
    signal viewChosen(string key)

    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }

    // The field that types sits inside the search field, which is no focus scope of its own.
    function searchFocused() {
        for (let item = root.Window.activeFocusItem; item; item = item.parent) {
            if (item === search)
                return true;
        }
        return false;
    }

    height: pillHeight

    // Left grouped pill: Menu/Profile (first) + Search (last)
    Row {
        id: searchGroup
        anchors.left: parent.left
        anchors.top: parent.top
        spacing: root.pillGap

        // Fullscreen Profile chip (expands to large Solaris banner card with avatar + name + tag when profilePreview is true)
        Rectangle {
            id: profilePill
            visible: root.isFullscreen
            opacity: root.sidebarOpened ? 0 : 1
            activeFocusOnTab: true
            readonly property bool profileExpanded: root.profilePreview || root.onHome
            width: profileExpanded ? 320 : (profilePillRow.implicitWidth + Theme.spacingL + Theme.spacingS)
            height: profileExpanded ? 84 : root.pillHeight
            readonly property bool active: profilePillMouse.containsMouse || activeFocus || profileExpanded
            readonly property real fsR: SettingsData.fsCornerRadius ?? Theme.cornerRadiusM
            readonly property real fsAlpha: (SettingsData.fsUiTransparency ?? 65) / 100
            topLeftRadius: height / 2
            bottomLeftRadius: height / 2
            topRightRadius: profileExpanded ? fsR : (active ? root.outerR : root.innerR)
            bottomRightRadius: profileExpanded ? fsR : (active ? root.outerR : root.innerR)
            color: active
                ? Theme.withAlpha(Theme.surfaceContainerHighest, Math.min(0.95, fsAlpha + 0.16))
                : Theme.withAlpha(Theme.surfaceContainerHigh, fsAlpha)
            border.width: activeFocus ? Theme.currentRingWidth : 1
            border.color: activeFocus ? Theme.focusRingColor : (profilePill.profileExpanded || profilePillMouse.containsMouse ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.45))
            clip: true

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

            ClippingRectangle {
                anchors.fill: parent
                topLeftRadius: parent.topLeftRadius
                bottomLeftRadius: parent.bottomLeftRadius
                topRightRadius: parent.topRightRadius
                bottomRightRadius: parent.bottomRightRadius
                color: "transparent"
                visible: opacity > 0.01
                opacity: profilePill.profileExpanded ? 0.78 : 0
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200 } }

                Image {
                    anchors.fill: parent
                    source: {
                        const b = SettingsData.profileBanner || "01.png";
                        return (b.startsWith("/") || b.startsWith("file://")) ? Paths.fileUrl(b) : Qt.resolvedUrl("../../Assets/profile/" + b);
                    }
                    fillMode: Image.PreserveAspectCrop
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.withAlpha("#000000", 0.55) }
                        GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.16) }
                    }
                }
            }

            Keys.onReturnPressed: event => { root.appMenuRequested(); event.accepted = true; }
            Keys.onSpacePressed: event => { root.appMenuRequested(); event.accepted = true; }
            Keys.onLeftPressed: event => {
                if (addButton.visible)
                    addButton.forceActiveFocus();
                else
                    viewButton.forceActiveFocus();
                SoundService.playNav();
                event.accepted = true;
            }
            Keys.onRightPressed: event => { root.focusSearch(); SoundService.playNav(); event.accepted = true; }
            Keys.onDownPressed: event => { root.leaveRequested(); event.accepted = true; }

            Row {
                id: profilePillRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: profilePill.profileExpanded ? 8 : 5
                spacing: profilePill.profileExpanded ? Theme.spacingM : Theme.spacingS

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: profilePill.profileExpanded ? 68 : (root.pillHeight - 10)
                    height: width
                    radius: width / 2
                    clip: true
                    color: Theme.surfaceContainerHighest
                    border.width: profilePill.profileExpanded ? 2 : 0
                    border.color: Theme.withAlpha("#ffffff", 0.4)
                    Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Image {
                        anchors.fill: parent
                        source: {
                            const a = SettingsData.profileAvatar || "01.png";
                            return (a.startsWith("/") || a.startsWith("file://")) ? Paths.fileUrl(a) : Qt.resolvedUrl("../../Assets/avatar/" + a);
                        }
                        fillMode: Image.PreserveAspectCrop
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    StyledText {
                        text: SettingsData.profileName || I18n.tr("Player")
                        font.pixelSize: profilePill.profileExpanded ? Theme.fontSizeLarge : Theme.fontSizeSmall
                        font.weight: Font.Bold
                        color: profilePill.profileExpanded ? "#ffffff" : Theme.surfaceText
                        rightPadding: Theme.spacingXS
                    }

                    Rectangle {
                        visible: profilePill.profileExpanded && (SettingsData.profileBadge || "") !== ""
                        width: ppBadgeTxt.implicitWidth + 10
                        height: 18
                        radius: 5
                        color: Theme.withAlpha("#000000", 0.5)

                        StyledText {
                            id: ppBadgeTxt
                            anchors.centerIn: parent
                            text: SettingsData.profileBadge
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: "#efefef"
                        }
                    }
                }
            }

            MouseArea {
                id: profilePillMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.appMenuRequested()
            }
        }

        Rectangle {
            id: menuPill
            visible: !root.isFullscreen && root.carouselMode
            activeFocusOnTab: visible
            width: root.pillHeight
            height: root.pillHeight
            readonly property bool active: menuMouse.containsMouse || menuMouse.pressed || activeFocus
            readonly property real fsAlpha: (SettingsData.fsUiTransparency ?? 65) / 100
            topLeftRadius: root.outerR
            bottomLeftRadius: root.outerR
            topRightRadius: active ? root.outerR : root.innerR
            bottomRightRadius: active ? root.outerR : root.innerR
            color: menuMouse.pressed
                ? Theme.withAlpha(Theme.primary, 0.24)
                : (menuMouse.containsMouse
                    ? Theme.withAlpha(Theme.surfaceContainerHighest, root.fsStyle ? Math.min(0.95, fsAlpha + 0.16) : 0.9)
                    : Theme.withAlpha(Theme.surfaceContainerHigh, root.fsStyle ? fsAlpha : 0.72))
            border.width: activeFocus ? Theme.currentRingWidth : 1
            border.color: activeFocus ? Theme.focusRingColor : (Theme.outlineMedium ?? Theme.outlineVariant)

            Keys.onReturnPressed: event => { root.appMenuRequested(); event.accepted = true; }
            Keys.onSpacePressed: event => { root.appMenuRequested(); event.accepted = true; }
            Keys.onLeftPressed: event => {
                if (addButton.visible)
                    addButton.forceActiveFocus();
                else
                    viewButton.forceActiveFocus();
                SoundService.playNav();
                event.accepted = true;
            }
            Keys.onRightPressed: event => { root.focusSearch(); SoundService.playNav(); event.accepted = true; }
            Keys.onDownPressed: event => { root.leaveRequested(); event.accepted = true; }

            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

            DRipple {
                id: menuRipple
                rippleColor: Theme.primary
                topLeftRadius: menuPill.topLeftRadius
                bottomLeftRadius: menuPill.bottomLeftRadius
                topRightRadius: menuPill.topRightRadius
                bottomRightRadius: menuPill.bottomRightRadius
            }

            DIcon {
                anchors.centerIn: parent
                name: "menu"
                size: Theme.iconSizeMedium
                color: menuMouse.containsMouse ? Theme.primary : Theme.surfaceText
            }

            DTooltipHost {
                anchors.fill: parent
                text: I18n.tr("Menu")
            }

            MouseArea {
                id: menuMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => menuRipple.trigger(mouse.x, mouse.y)
                onClicked: root.appMenuRequested()
            }
        }

        Rectangle {
            id: searchPill
            property bool _searchHoverLatched: false
            readonly property bool expanded: !root.fsStyle || search.activeFocus || _searchHoverLatched || search.text !== ""
            readonly property real collapsedWidth: Gamepad.hinting ? root.pillHeight + 36 : root.pillHeight
            readonly property real expandedWidth: Math.min(360, Math.max(180, root.width - actions.width - (menuPill.visible ? menuPill.width + root.pillGap : 0) - Theme.spacingM))
            visible: opacity > 0.01
            opacity: root.onHome ? 0 : 1
            scale: root.onHome ? 0.88 : 1.0
            enabled: !root.onHome
            width: root.onHome ? 0 : (expanded ? expandedWidth : collapsedWidth)

            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            height: root.pillHeight
            readonly property bool active: search.activeFocus || _searchHoverLatched
            topLeftRadius: ((!menuPill.visible && !profilePill.visible) || active) ? root.outerR : root.innerR
            bottomLeftRadius: ((!menuPill.visible && !profilePill.visible) || active) ? root.outerR : root.innerR
            topRightRadius: root.outerR
            bottomRightRadius: root.outerR
            color: active
                ? Theme.withAlpha(Theme.surfaceContainerHighest, root.fsStyle ? Math.min(0.95, ((SettingsData.fsUiTransparency ?? 65) / 100) + 0.15) : 0.9)
                : Theme.withAlpha(Theme.surfaceContainerHigh, root.fsStyle ? ((SettingsData.fsUiTransparency ?? 65) / 100) : 0.72)
            border.width: search.activeFocus ? Theme.currentRingWidth : 1
            border.color: search.activeFocus ? Theme.focusRingColor : (Theme.outlineMedium ?? Theme.outlineVariant)
            clip: true

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

            Timer {
                id: searchHoverTimer
                interval: 220
                onTriggered: {
                    if (!searchHover.hovered)
                        searchPill._searchHoverLatched = false;
                }
            }

            HoverHandler {
                id: searchHover
                cursorShape: searchPill.expanded ? Qt.IBeamCursor : Qt.PointingHandCursor
                onHoveredChanged: {
                    if (hovered) {
                        searchHoverTimer.stop();
                        searchPill._searchHoverLatched = true;
                    } else {
                        searchHoverTimer.restart();
                    }
                }
            }

            TapHandler {
                onTapped: {
                    if (!search.activeFocus)
                        search.forceActiveFocus();
                }
            }

            DIcon {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: Theme.iconSizeMedium
                color: search.activeFocus ? Theme.primary : Theme.surfaceVariantText
            }

            TextInput {
                id: search

                readonly property int padDoneKey: Qt.Key_Down

                anchors.left: searchIcon.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: clearBtn.visible ? clearBtn.left : (searchPadBtn.visible ? searchPadBtn.left : parent.right)
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                opacity: searchPill.expanded ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }
                font.pixelSize: Theme.fontSizeMedium
                font.family: Theme.fontFamily
                color: Theme.surfaceText
                selectionColor: Theme.withAlpha(Theme.primary, 0.35)
                selectedTextColor: Theme.surfaceText
                clip: true
                Keys.onDownPressed: root.leaveRequested()
                Keys.onEscapePressed: root.searchEnded()
                Keys.onLeftPressed: event => {
                    if (text === "" || cursorPosition <= 0) {
                        if (profilePill.visible)
                            profilePill.forceActiveFocus();
                        else if (menuPill.visible)
                            menuPill.forceActiveFocus();
                        else if (addButton.visible)
                            addButton.forceActiveFocus();
                        else
                            viewButton.forceActiveFocus();
                        SoundService.playNav();
                        event.accepted = true;
                    } else {
                        event.accepted = false;
                    }
                }
                Keys.onRightPressed: event => {
                    if (text === "" || cursorPosition >= text.length) {
                        if (detailsButton.visible)
                            detailsButton.forceActiveFocus();
                        else if (downloadsButton.visible)
                            downloadsButton.forceActiveFocus();
                        else
                            viewButton.forceActiveFocus();
                        SoundService.playNav();
                        event.accepted = true;
                    } else {
                        event.accepted = false;
                    }
                }
                onAccepted: root.searchAccepted()

                StyledText {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: root.gameCount === 0 ? I18n.tr("Search games") : root.gameCount === 1 ? I18n.tr("Search 1 game") : I18n.tr("Search %1 games").arg(root.gameCount)
                    color: Theme.surfaceVariantText
                    opacity: 0.72
                    font.pixelSize: Theme.fontSizeMedium
                    visible: search.text === ""
                    elide: Text.ElideRight
                }
            }

            DActionButton {
                id: clearBtn
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text !== ""
                buttonSize: Theme.iconButtonSize - 4
                iconName: "close"
                iconSize: Theme.iconSizeSmall
                onClicked: {
                    search.text = "";
                    search.forceActiveFocus();
                }
            }

            PadButton {
                id: searchPadBtn
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                visible: Gamepad.hinting && search.text === ""
                button: "search"
                tint: Theme.surfaceVariantText
            }
        }
    }

    // Right grouped pill bar: [Downloads?] [Details?] [View & Sort] [Add]
    Row {
        id: actions

            anchors.right: parent.right
            anchors.top: parent.top
            spacing: root.pillGap

        // Right-most Clock pill placeholder removed from start of actions (now anchored last below)

        readonly property bool hasDownloads: downloadsButton.visible
        readonly property bool hasDetails: detailsButton.visible

        Rectangle {
            id: downloadsButton

            property bool manualExpanded: false
            property bool pinWhileWorking: false
            property bool peeking: false
            property bool _dlHoverLatched: false
            property int dlCursor: 0
            readonly property bool expanded: manualExpanded || pinWhileWorking || peeking || activeFocus || _dlHoverLatched
            readonly property var activeDl: Downloads.primary
            readonly property bool isWorking: Downloads.isWorking(activeDl)
            readonly property real pct: (activeDl && activeDl.total > 0) ? Math.min(1, Math.max(0, activeDl.done / activeDl.total)) : Downloads.progress
            readonly property bool userActive: _dlHoverLatched || downloadsMouse.pressed || manualExpanded || activeFocus
            readonly property bool active: userActive || peeking || pinWhileWorking
            readonly property real expandedWidth: Math.min(360, Math.max(290, root.width * 0.30))
            readonly property real expandedHeight: Math.max(root.pillHeight, cardCol.implicitHeight + Theme.spacingM * 2)
            readonly property real cardRadius: root.fsStyle ? (SettingsData.fsCornerRadius ?? 20) : (Theme.groupedListOuterRadius ?? 20)

            Connections {
                target: Games
                function onMetadataRefreshStarted() {
                    downloadsButton.pinWhileWorking = true;
                    downloadsButton.peeking = false;
                }
            }
            Connections {
                target: Downloads
                function onWorkingChanged() {
                    if (Downloads.working.length === 0)
                        downloadsButton.pinWhileWorking = false;
                }
            }

            function stopEntry(d) {
                if (!d)
                    return;
                if (["sizes", "metadata", "achievements", "hltb", "ratings", "tunes"].includes(d.kind))
                    Backend.call("jobs.cancel", { "kind": d.kind, "name": d.name });
                else
                    Downloads.cancel(d.name);
            }

            HoverHandler {
                id: dlCardHover
                onHoveredChanged: {
                    if (hovered) {
                        dlHoverCollapseTimer.stop();
                        downloadsButton._dlHoverLatched = true;
                    } else {
                        dlHoverCollapseTimer.restart();
                    }
                }
            }

            Timer {
                id: dlHoverCollapseTimer
                interval: 260
                repeat: false
                onTriggered: {
                    if (!dlCardHover.hovered)
                        downloadsButton._dlHoverLatched = false;
                }
            }

            function iconFor(dl) {
                if (!dl)
                    return "downloading";
                if (dl.stage === "failed")
                    return "error";
                if (dl.stage === "paused")
                    return "pause";
                if (dl.stage === "unpack")
                    return "unarchive";
                if (dl.stage === "setup")
                    return "build";
                if (dl.kind === "artwork")
                    return "image";
                if (dl.kind === "metadata")
                    return "description";
                if (dl.kind === "sizes")
                    return "hard_drive";
                if (dl.kind === "achievements")
                    return "emoji_events";
                if (dl.kind === "ratings")
                    return "star";
                if (dl.kind === "tunes")
                    return "music_note";
                if (dl.kind === "hltb")
                    return "hourglass_bottom";
                if (dl.kind === "tool")
                    return "extension";
                return "downloading";
            }

            function peek() {
                if (Downloads.names.length === 0)
                    return;
                peeking = true;
                autoCollapseTimer.restart();
            }

            Timer {
                id: autoCollapseTimer
                interval: 3500
                onTriggered: downloadsButton.peeking = false
            }

            Connections {
                target: root
                function onIsFullscreenChanged() {
                    if (root.isFullscreen && Downloads.names.length > 0)
                        downloadsButton.peek();
                    else if (!root.isFullscreen) {
                        autoCollapseTimer.stop();
                        downloadsButton.peeking = false;
                    }
                }
            }

            Connections {
                target: Downloads
                function onNamesChanged() {
                    if (Downloads.names.length === 0) {
                        autoCollapseTimer.stop();
                        downloadsButton.peeking = false;
                        downloadsButton.manualExpanded = false;
                    }
                }
            }

            Component.onCompleted: {
                if (root.isFullscreen && Downloads.names.length > 0)
                    peek();
            }

            visible: Downloads.names.length > 0
            activeFocusOnTab: visible
            focus: false
            width: expanded ? expandedWidth : root.pillHeight
            height: expanded ? expandedHeight : root.pillHeight
            clip: true
            topLeftRadius: expanded ? cardRadius : root.outerR
            bottomLeftRadius: expanded ? cardRadius : root.outerR
            topRightRadius: (expanded || active) ? (expanded ? cardRadius : root.outerR) : root.innerR
            bottomRightRadius: (expanded || active) ? (expanded ? cardRadius : root.outerR) : root.innerR
            color: expanded
                ? Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.94, Theme.floatingWindowTransparency))
                : (active ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72))
            border.width: activeFocus ? Theme.currentRingWidth : (peeking && !userActive ? 0 : 1)
            border.color: activeFocus ? Theme.focusRingColor : (userActive ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))
            z: expanded ? 90 : 0

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 150 } }

            Keys.onReturnPressed: event => {
                if (expanded && Downloads.list.length > 0) {
                    const idx = Math.max(0, Math.min(dlCursor, Downloads.list.length - 1));
                    stopEntry(Downloads.list[idx]);
                    SoundService.playActivate();
                } else {
                    autoCollapseTimer.stop();
                    peeking = false;
                    manualExpanded = true;
                    dlCursor = 0;
                    SoundService.playActivate();
                }
                event.accepted = true;
            }
            Keys.onSpacePressed: event => {
                if (expanded && Downloads.list.length > 0) {
                    const idx = Math.max(0, Math.min(dlCursor, Downloads.list.length - 1));
                    stopEntry(Downloads.list[idx]);
                    SoundService.playActivate();
                } else {
                    autoCollapseTimer.stop();
                    peeking = false;
                    manualExpanded = true;
                    dlCursor = 0;
                    SoundService.playActivate();
                }
                event.accepted = true;
            }
            Keys.onUpPressed: event => {
                if (expanded && Downloads.list.length > 0) {
                    dlCursor = (dlCursor - 1 + Downloads.list.length) % Downloads.list.length;
                    SoundService.playNav();
                    event.accepted = true;
                }
            }
            Keys.onDownPressed: event => {
                if (expanded && Downloads.list.length > 0) {
                    dlCursor = (dlCursor + 1) % Downloads.list.length;
                    SoundService.playNav();
                    event.accepted = true;
                } else {
                    root.leaveRequested();
                    SoundService.playNav();
                    event.accepted = true;
                }
            }
            Keys.onEscapePressed: event => {
                if (manualExpanded || peeking || _dlHoverLatched || pinWhileWorking) {
                    autoCollapseTimer.stop();
                    peeking = false;
                    manualExpanded = false;
                    _dlHoverLatched = false;
                    pinWhileWorking = false;
                    SoundService.playNav();
                } else {
                    root.leaveRequested();
                }
                event.accepted = true;
            }
            Keys.onLeftPressed: event => {
                if (detailsButton.visible)
                    detailsButton.forceActiveFocus();
                else
                    root.focusSearch();
                SoundService.playNav();
                event.accepted = true;
            }
            Keys.onRightPressed: event => {
                viewButton.forceActiveFocus();
                SoundService.playNav();
                event.accepted = true;
            }

            DRipple {
                id: downloadsRipple
                rippleColor: Theme.primary
                topLeftRadius: downloadsButton.topLeftRadius
                bottomLeftRadius: downloadsButton.bottomLeftRadius
                topRightRadius: downloadsButton.topRightRadius
                bottomRightRadius: downloadsButton.bottomRightRadius
            }

            // Collapsed state: circular wavy progress ring + contextual icon
            Item {
                width: root.pillHeight
                height: root.pillHeight
                anchors.top: parent.top
                anchors.right: parent.right
                opacity: downloadsButton.expanded ? 0 : 1
                visible: opacity > 0.01

                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }

                DCircularWavyProgress {
                    anchors.fill: parent
                    anchors.margins: 4
                    progress: downloadsButton.pct
                    indeterminate: (downloadsButton.activeDl?.total ?? 0) <= 0
                    color: downloadsButton.activeDl?.stage === "failed" ? Theme.error : (downloadsButton.isWorking ? Theme.primary : Theme.outline)
                    trackColor: Theme.withAlpha(Theme.surfaceText, 0.16)
                    strokeWidth: 2.5
                    trackStrokeWidth: 2
                    wavelength: 10
                    maxWaveAmplitude: 1.4
                    wavy: downloadsButton.isWorking
                }

                DIcon {
                    anchors.centerIn: parent
                    name: downloadsButton.iconFor(downloadsButton.activeDl)
                    size: Theme.iconSizeSmall
                    color: downloadsButton.activeDl?.stage === "failed" ? Theme.error : (downloadsButton.active ? Theme.primary : Theme.surfaceText)
                }

                Rectangle {
                    visible: Downloads.names.length > 1
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 2
                    anchors.rightMargin: 2
                    width: Math.max(16, dlCountTxt.implicitWidth + 6)
                    height: 16
                    radius: 8
                    color: Theme.primary

                    StyledText {
                        id: dlCountTxt
                        anchors.centerIn: parent
                        text: String(Downloads.names.length)
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.primaryText ?? "#ffffff"
                    }
                }
            }

            // Expanded state: segmented M3E cards matching Sort & GameMenu, with hover/focus-only X stop button
            Column {
                id: cardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingS
                spacing: Theme.groupedListGap ?? 4
                opacity: downloadsButton.expanded ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180 } }

                Repeater {
                    model: Downloads.list

                    Rectangle {
                        id: dlEntry
                        required property var modelData
                        required property int index
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === Downloads.list.length - 1
                        readonly property real outerR: Math.max(8, (SettingsData.fsCornerRadius ?? 18) - 4)
                        readonly property real innerR: 6
                        readonly property bool entryWorking: Downloads.isWorking(modelData)
                        readonly property real entryPct: (modelData && modelData.total > 0) ? Math.min(1, Math.max(0, modelData.done / modelData.total)) : 0
                        readonly property bool entryFailed: modelData?.stage === "failed"
                        readonly property bool isPadSelected: downloadsButton.activeFocus && downloadsButton.expanded && index === downloadsButton.dlCursor
                        readonly property bool rowHot: entryHover.hovered || cancelHover.hovered || isPadSelected
                        readonly property bool showCancel: rowHot

                        width: cardCol.width
                        height: dlInnerCol.implicitHeight + Theme.spacingM * 1.4
                        topLeftRadius: (isFirst || rowHot) ? outerR : innerR
                        topRightRadius: (isFirst || rowHot) ? outerR : innerR
                        bottomLeftRadius: (isLast || rowHot) ? outerR : innerR
                        bottomRightRadius: (isLast || rowHot) ? outerR : innerR
                        color: rowHot
                            ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.90)
                            : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72)
                        border.width: isPadSelected ? Theme.currentRingWidth : 1
                        border.color: isPadSelected ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.35)

                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                        HoverHandler {
                            id: entryHover
                        }

                        Column {
                            id: dlInnerCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            spacing: Theme.spacingS

                            Row {
                                width: parent.width
                                spacing: Theme.spacingM

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 36
                                    height: 36
                                    radius: 18
                                    color: dlEntry.entryFailed
                                        ? Theme.withAlpha(Theme.error, 0.16)
                                        : Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                                    DIcon {
                                        anchors.centerIn: parent
                                        visible: dlEntry.modelData?.kind !== "hltb"
                                        name: downloadsButton.iconFor(dlEntry.modelData)
                                        size: 18
                                        color: dlEntry.entryFailed ? Theme.error : Theme.primary
                                    }

                                    Item {
                                        anchors.centerIn: parent
                                        visible: dlEntry.modelData?.kind === "hltb"
                                        width: 12
                                        height: 20
                                        Image {
                                            id: dlHltbImg
                                            anchors.fill: parent
                                            source: Qt.resolvedUrl("../../Assets/logos/hltb.png")
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: dlHltbImg
                                            source: dlHltbImg
                                            colorization: 1.0
                                            colorizationColor: dlEntry.entryFailed ? Theme.error : Theme.primary
                                        }
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - 36 - Theme.spacingM * 2 - dlRightGroup.width)
                                    spacing: 1

                                    StyledText {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: Font.DemiBold
                                        color: Theme.surfaceText
                                        text: dlEntry.modelData.stage === "unpack"
                                            ? I18n.tr("Installing %1").arg(dlEntry.modelData.name)
                                            : (dlEntry.modelData.kind === "artwork" ? I18n.tr("Fetching Artwork") : dlEntry.modelData.name)
                                    }

                                    StyledText {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        font.pixelSize: Theme.fontSizeSmall
                                        color: dlEntry.entryFailed ? Theme.error : Theme.surfaceVariantText
                                        text: Downloads.status(dlEntry.modelData)
                                    }
                                }

                                // Grouped [Percentage | X Close] pill pair: X animates in pushing % left (first + last corners)
                                Row {
                                    id: dlRightGroup
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: dlEntry.showCancel ? 3 : 0

                                    Behavior on spacing { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        id: entryPctPill
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: (dlEntry.modelData?.total ?? 0) > 0
                                        width: entryPctLabel.implicitWidth + Theme.spacingM
                                        height: 26
                                        topLeftRadius: 13
                                        bottomLeftRadius: 13
                                        topRightRadius: dlEntry.showCancel ? 5 : 13
                                        bottomRightRadius: dlEntry.showCancel ? 5 : 13
                                        color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        StyledText {
                                            id: entryPctLabel
                                            anchors.centerIn: parent
                                            font.pixelSize: Theme.fontSizeSmall - 1
                                            font.weight: Font.Bold
                                            color: Theme.primary
                                            text: Math.round(dlEntry.entryPct * 100) + "%"
                                        }
                                    }

                                    Rectangle {
                                        id: cancelBtn
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: dlEntry.showCancel ? 26 : 0
                                        height: 26
                                        opacity: dlEntry.showCancel ? 1 : 0
                                        visible: width > 1
                                        clip: true
                                        topLeftRadius: (entryPctPill.visible ? 5 : 13)
                                        bottomLeftRadius: (entryPctPill.visible ? 5 : 13)
                                        topRightRadius: 13
                                        bottomRightRadius: 13
                                        color: cancelHover.hovered ? Theme.withAlpha(Theme.error, 0.24) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.9)
                                        border.width: dlEntry.showCancel ? 1 : 0
                                        border.color: cancelHover.hovered ? Theme.error : Theme.withAlpha(Theme.outlineVariant, 0.5)

                                        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }

                                        DIcon {
                                            anchors.centerIn: parent
                                            name: "close"
                                            size: 14
                                            color: cancelHover.hovered ? Theme.error : Theme.surfaceText
                                        }

                                        HoverHandler {
                                            id: cancelHover
                                        }

                                        MouseArea {
                                            id: cancelMouse
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: downloadsButton.stopEntry(dlEntry.modelData)
                                        }
                                    }
                                }
                            }

                            M3WaveProgress {
                                width: parent.width
                                height: 10
                                visible: !dlEntry.entryFailed
                                value: dlEntry.entryPct
                                isPlaying: dlEntry.entryWorking
                                lineWidth: 3
                                wavelength: 18
                                amp: 2
                                fillColor: Theme.primary
                                trackColor: Theme.withAlpha(Theme.surfaceText, 0.14)
                                showPlayhead: false
                                roundEnds: true
                            }
                        }
                    }
                }

                // Controller-only hints footer matching Sort popup
                Row {
                    visible: downloadsButton.expanded && Downloads.list.length > 0 && (Gamepad.hinting || Gamepad.inUse)
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: Theme.spacingS
                    bottomPadding: Theme.spacingXS
                    spacing: Theme.spacingM

                    Row {
                        spacing: Theme.spacingXS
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
                            text: I18n.tr("Stop")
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

            DTooltipHost {
                anchors.fill: parent
                enabled: !downloadsButton.expanded
                text: Downloads.status(downloadsButton.activeDl) || I18n.tr("Downloads")
            }

            MouseArea {
                id: downloadsMouse
                anchors.fill: parent
                enabled: !downloadsButton.expanded
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => downloadsRipple.trigger(mouse.x, mouse.y)
                onClicked: {
                    autoCollapseTimer.stop();
                    downloadsButton.peeking = false;
                    downloadsButton.manualExpanded = !downloadsButton.manualExpanded;
                }
            }
        }

        Rectangle {
            id: detailsButton

            visible: root.canShowDetails
            activeFocusOnTab: visible
            width: root.pillHeight
            height: root.pillHeight
            readonly property bool isFirst: !actions.hasDownloads
            readonly property bool active: detailsMouse.containsMouse || detailsMouse.pressed || root.detailsShown || activeFocus
            topLeftRadius: (isFirst || active) ? root.outerR : root.innerR
            bottomLeftRadius: (isFirst || active) ? root.outerR : root.innerR
            topRightRadius: active ? root.outerR : root.innerR
            bottomRightRadius: active ? root.outerR : root.innerR
            color: root.detailsShown
                ? Theme.withAlpha(Theme.primary, 0.22)
                : (detailsMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.9) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72))
            border.width: activeFocus ? Theme.currentRingWidth : 1
            border.color: activeFocus ? Theme.focusRingColor : (active ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))

            Keys.onReturnPressed: root.detailsToggled()
            Keys.onSpacePressed: root.detailsToggled()
            Keys.onDownPressed: root.leaveRequested()
        Keys.onLeftPressed: event => {
            root.focusSearch();
            SoundService.playNav();
            event.accepted = true;
        }
        Keys.onRightPressed: event => {
            if (downloadsButton.visible)
                downloadsButton.forceActiveFocus();
            else
                viewButton.forceActiveFocus();
            SoundService.playNav();
            event.accepted = true;
        }

            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

            DRipple {
                id: detailsRipple
                rippleColor: Theme.primary
                topLeftRadius: detailsButton.topLeftRadius
                bottomLeftRadius: detailsButton.bottomLeftRadius
                topRightRadius: detailsButton.topRightRadius
                bottomRightRadius: detailsButton.bottomRightRadius
            }

            DIcon {
                anchors.centerIn: parent
                name: root.detailsShown ? "right_panel_close" : "right_panel_open"
                size: Theme.iconSizeMedium
                color: root.detailsShown || detailsMouse.containsMouse ? Theme.primary : Theme.surfaceVariantText
            }

            DTooltipHost {
                anchors.fill: parent
                text: root.detailsShown ? I18n.tr("Hide details (F9)") : I18n.tr("Show details (F9)")
            }

            MouseArea {
                id: detailsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => detailsRipple.trigger(mouse.x, mouse.y)
                onClicked: root.detailsToggled()
            }
        }

        Rectangle {
            id: viewButton
            visible: opacity > 0.01
            opacity: root.onHome ? 0 : 1
            scale: root.onHome ? 0.88 : 1.0
            enabled: !root.onHome

            Behavior on opacity {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                enabled: Theme.animationsEnabled
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            property bool manualExpanded: false
            property int sortCursor: 0
            readonly property var sortChoices: [
                ["name", I18n.tr("Name (A–Z)")],
                ["recent", I18n.tr("Last played (Latest–Oldest)")],
                ["playtime", I18n.tr("Playtime (Highest–Lowest)")],
                ["added", I18n.tr("Added (Newest–Oldest)")],
                ["size", I18n.tr("Size (Largest–Smallest)")],
                ["size_asc", I18n.tr("Size (Smallest–Largest)")],
                ["rating", I18n.tr("Rating (Highest–Lowest)")]
            ]
            property bool _viewHoverLatched: false
            readonly property bool expanded: manualExpanded || activeFocus || _viewHoverLatched
            readonly property bool isFirst: !actions.hasDownloads && !actions.hasDetails
            readonly property bool isLast: !addButton.visible && !fsClockPill.visible
            readonly property bool active: _viewHoverLatched || viewMouse.pressed || manualExpanded || activeFocus

            HoverHandler {
                id: viewHoverHandler
                onHoveredChanged: {
                    if (hovered) {
                        viewHoverTimer.stop();
                        viewButton._viewHoverLatched = true;
                    } else {
                        viewHoverTimer.restart();
                    }
                }
            }
            Timer {
                id: viewHoverTimer
                interval: 280
                repeat: false
                onTriggered: {
                    if (!viewHoverHandler.hovered)
                        viewButton._viewHoverLatched = false;
                }
            }
            readonly property real expandedWidth: root.isFullscreen ? 248 : 256
            readonly property real expandedHeight: Math.max(root.pillHeight, viewCardCol.implicitHeight + Theme.spacingM * 2)
            readonly property real cardRadius: root.fsStyle ? (SettingsData.fsCornerRadius ?? 20) : (Theme.groupedListOuterRadius ?? 20)

            activeFocusOnTab: true
            width: expanded ? expandedWidth : root.pillHeight
            height: expanded ? expandedHeight : root.pillHeight
            clip: true
            topLeftRadius: expanded ? cardRadius : ((isFirst || active) ? root.outerR : root.innerR)
            bottomLeftRadius: expanded ? cardRadius : ((isFirst || active) ? root.outerR : root.innerR)
            topRightRadius: expanded ? cardRadius : ((isLast || active) ? root.outerR : root.innerR)
            bottomRightRadius: expanded ? cardRadius : ((isLast || active) ? root.outerR : root.innerR)
            color: expanded
                ? Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.94, Theme.floatingWindowTransparency))
                : (active ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.72))
            border.width: activeFocus ? Theme.currentRingWidth : 1
            border.color: activeFocus ? Theme.focusRingColor : (active ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant))
            z: expanded ? 85 : 0

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: Theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

            onActiveFocusChanged: {
                if (activeFocus) {
                    const idx = sortChoices.findIndex(s => s[0] === SettingsData.sortBy);
                    sortCursor = Math.max(0, idx);
                } else {
                    manualExpanded = false;
                }
            }

            Keys.onUpPressed: event => {
                if (expanded) {
                    sortCursor = (sortCursor - 1 + sortChoices.length) % sortChoices.length;
                    SoundService.playNav();
                    event.accepted = true;
                }
            }
            Keys.onDownPressed: event => {
                if (expanded) {
                    sortCursor = (sortCursor + 1) % sortChoices.length;
                    SoundService.playNav();
                    event.accepted = true;
                } else {
                    SoundService.playNav();
                    root.leaveRequested();
                }
            }
            Keys.onReturnPressed: event => {
                if (expanded) {
                    const picked = sortChoices[sortCursor];
                    if (picked)
                        SettingsData.sortBy = picked[0];
                    manualExpanded = false;
                    root.leaveRequested();
                } else {
                    manualExpanded = true;
                }
                event.accepted = true;
            }
            Keys.onSpacePressed: event => {
                if (expanded) {
                    const picked = sortChoices[sortCursor];
                    if (picked)
                        SettingsData.sortBy = picked[0];
                    manualExpanded = false;
                    root.leaveRequested();
                } else {
                    manualExpanded = true;
                }
                event.accepted = true;
            }
            Keys.onEscapePressed: event => {
                manualExpanded = false;
                event.accepted = true;
                Qt.callLater(root.leaveRequested);
            }
            Keys.onLeftPressed: event => {
                if (manualExpanded) {
                    event.accepted = true;
                    return;
                }
                if (downloadsButton.visible)
                    downloadsButton.forceActiveFocus();
                else if (detailsButton.visible)
                    detailsButton.forceActiveFocus();
                else
                    root.focusSearch();
                SoundService.playNav();
                event.accepted = true;
            }
            Keys.onRightPressed: event => {
                if (manualExpanded) {
                    event.accepted = true;
                    return;
                }
                if (addButton.visible)
                    addButton.forceActiveFocus();
                else if (profilePill.visible)
                    profilePill.forceActiveFocus();
                else if (menuPill.visible)
                    menuPill.forceActiveFocus();
                else
                    root.focusSearch();
                SoundService.playNav();
                event.accepted = true;
            }

            DRipple {
                id: viewRipple
                rippleColor: Theme.primary
                topLeftRadius: viewButton.topLeftRadius
                bottomLeftRadius: viewButton.bottomLeftRadius
                topRightRadius: viewButton.topRightRadius
                bottomRightRadius: viewButton.bottomRightRadius
            }

            // Collapsed icon
            Item {
                width: root.pillHeight
                height: root.pillHeight
                anchors.top: parent.top
                anchors.right: parent.right
                opacity: viewButton.expanded ? 0 : 1
                visible: opacity > 0.01

                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 140 } }

                DIcon {
                    anchors.centerIn: parent
                    name: root.isFullscreen ? "sort" : root.view.icon
                    size: Theme.iconSizeMedium
                    color: (root.platform || viewButton.active) ? Theme.primary : Theme.surfaceVariantText
                }
            }

            // Expanded M3E View & Sort card (Sort-only in fullscreen)
            Column {
                id: viewCardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingXS
                opacity: viewButton.expanded ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180 } }

                Row {
                    width: parent.width
                    spacing: Theme.spacingS
                    bottomPadding: Theme.spacingXXS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "sort"
                        size: 16
                        color: Theme.primary
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.isFullscreen ? I18n.tr("Sort by") : I18n.tr("View & sort")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.primary
                    }
                }

                Column {
                    visible: !root.isFullscreen
                    width: viewCardCol.width
                    spacing: Theme.groupedListGap ?? 4

                    Repeater {
                        model: root.isFullscreen ? [] : root.views

                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool chosen: root.view === modelData
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === root.views.length - 1
                            readonly property real outerR: Theme.groupedListOuterRadius ?? 14
                            readonly property real innerR: Theme.groupedListInnerRadius ?? 4
                            readonly property bool roundAll: chosen || vItemMouse.containsMouse

                            width: viewCardCol.width
                            height: 36
                            topLeftRadius: (isFirst || roundAll) ? outerR : innerR
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: (isLast || roundAll) ? outerR : innerR
                            bottomRightRadius: bottomLeftRadius
                            color: chosen
                                ? Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)
                                : (vItemMouse.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.1) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.5))

                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spacingM
                                anchors.rightMargin: Theme.spacingM
                                spacing: Theme.spacingS

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: chosen ? "check" : modelData.icon
                                    size: 16
                                    color: chosen ? Theme.primary : Theme.surfaceVariantText
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: chosen ? Font.DemiBold : Font.Normal
                                    color: chosen ? Theme.primary : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                id: vItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.viewChosen(modelData.key);
                                    viewButton.manualExpanded = false;
                                    root.leaveRequested();
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: !root.isFullscreen
                    width: viewCardCol.width
                    height: 1
                    color: Theme.outlineVariant
                }

                Column {
                    width: viewCardCol.width
                    spacing: Theme.groupedListGap ?? 4

                    Repeater {
                        model: viewButton.sortChoices

                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool chosen: SettingsData.sortBy === modelData[0]
                            readonly property bool cursorOn: viewButton.activeFocus && viewButton.sortCursor === index
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === viewButton.sortChoices.length - 1
                            readonly property real outerR: Theme.groupedListOuterRadius ?? 14
                            readonly property real innerR: Theme.groupedListInnerRadius ?? 4
                            readonly property bool roundAll: chosen || cursorOn || sItemMouse.containsMouse

                            width: viewCardCol.width
                            height: 36
                            topLeftRadius: (isFirst || roundAll) ? outerR : innerR
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: (isLast || roundAll) ? outerR : innerR
                            bottomRightRadius: bottomLeftRadius
                            color: chosen
                                ? Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)
                                : ((sItemMouse.containsMouse || cursorOn) ? Theme.withAlpha(Theme.surfaceText, 0.1) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.5))
                            border.width: (cursorOn && Gamepad.inUse) ? 1.5 : 0
                            border.color: Theme.focusRingColor

                            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 140 } }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: Theme.spacingM
                                anchors.rightMargin: Theme.spacingM
                                spacing: Theme.spacingS

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: chosen ? "check" : "sort"
                                    size: 16
                                    color: (chosen || cursorOn) ? Theme.primary : Theme.surfaceVariantText
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData[1]
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: (chosen || cursorOn) ? Font.DemiBold : Font.Normal
                                    color: (chosen || cursorOn) ? Theme.primary : Theme.surfaceText
                                }
                            }

                            MouseArea {
                                id: sItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsData.sortBy = modelData[0];
                                    viewButton.manualExpanded = false;
                                    root.leaveRequested();
                                }
                            }
                        }
                    }
                }

                // Centered gamepad hints footer (R-stick move, A select, B close)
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

            DTooltipHost {
                anchors.fill: parent
                enabled: !viewButton.expanded
                text: root.isFullscreen ? I18n.tr("Sort") : I18n.tr("View and sort")
            }

            MouseArea {
                id: viewMouse
                anchors.fill: parent
                enabled: !viewButton.expanded
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => viewRipple.trigger(mouse.x, mouse.y)
                onClicked: viewButton.manualExpanded = !viewButton.manualExpanded
            }
        }

        Rectangle {
            id: addButton

            visible: !root.isFullscreen && !root.carouselMode
            activeFocusOnTab: visible
            width: addRow.implicitWidth + Theme.spacingL * 1.4
            height: root.pillHeight
            readonly property bool active: addMouse.containsMouse || addMouse.pressed || (addMenu.item?.opened ?? false) || activeFocus
            topLeftRadius: active ? root.outerR : root.innerR
            bottomLeftRadius: active ? root.outerR : root.innerR
            topRightRadius: root.outerR
            bottomRightRadius: root.outerR
            color: addMouse.pressed ? Qt.darker(Theme.primary, 1.1) : Theme.primary
            border.width: activeFocus ? Theme.currentRingWidth : 0
            border.color: Theme.focusRingColor

            Keys.onReturnPressed: addMenu.get().openAt(0, height)
            Keys.onSpacePressed: addMenu.get().openAt(0, height)
            Keys.onDownPressed: root.leaveRequested()
            Keys.onLeftPressed: viewButton.forceActiveFocus()

            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 120 } }

            DRipple {
                id: addRipple
                rippleColor: Theme.onPrimary
                topLeftRadius: addButton.topLeftRadius
                bottomLeftRadius: addButton.bottomLeftRadius
                topRightRadius: addButton.topRightRadius
                bottomRightRadius: addButton.bottomRightRadius
            }

            Row {
                id: addRow
                anchors.centerIn: parent
                spacing: Theme.spacingXS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "add"
                    size: Theme.iconSizeMedium
                    color: Theme.onPrimary
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Add")
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.onPrimary
                }
            }

            MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => addRipple.trigger(mouse.x, mouse.y)
                onClicked: addMenu.get().openAt(0, height)
            }
        }

        // Right-most Clock pill (last-type grouped corner, smooth show/hide & seconds width animation)
        Rectangle {
            id: fsClockPill
            property date now: new Date()
            readonly property bool shown: root.fsStyle && SettingsData.showFullscreenClock
            visible: width > 1 || opacity > 0.01
            height: root.pillHeight
            width: shown ? Math.ceil(fsClockMetrics.width + Theme.spacingL * 1.4) : 0
            opacity: shown ? 1 : 0
            clip: true
            readonly property bool isFirst: root.onHome && !actions.hasDownloads && !actions.hasDetails && !addButton.visible
            topLeftRadius: isFirst ? root.outerR : root.innerR
            bottomLeftRadius: isFirst ? root.outerR : root.innerR
            topRightRadius: root.outerR
            bottomRightRadius: root.outerR

            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            color: Theme.withAlpha(Theme.surfaceContainerHigh, root.fsStyle ? ((SettingsData.fsUiTransparency ?? 66) / 100) : 0.62)
            border.width: opacity > 0.05 ? 1 : 0
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)

            Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            TextMetrics {
                id: fsClockMetrics
                font: fsClockTxt.font
                text: {
                    const sec = SettingsData.fullscreenClockSeconds;
                    return SettingsData.clockFormat === "12h"
                        ? (sec ? "00:00:00 PM" : "00:00 PM")
                        : (sec ? "00:00:00" : "00:00");
                }
            }

            Timer {
                interval: SettingsData.fullscreenClockSeconds ? 1000 : 15000
                running: fsClockPill.shown
                repeat: true
                triggeredOnStart: true
                onTriggered: fsClockPill.now = new Date()
            }

            StyledText {
                id: fsClockTxt
                anchors.centerIn: parent
                text: {
                    const sec = SettingsData.fullscreenClockSeconds;
                    const fmt = SettingsData.clockFormat === "12h"
                        ? (sec ? "h:mm:ss AP" : "h:mm AP")
                        : (sec ? "HH:mm:ss" : "HH:mm");
                    return Qt.formatDateTime(fsClockPill.now, fmt);
                }
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }
        }
    }

    OnDemand {
        id: downloadsMenu

        sourceComponent: DownloadsMenu {
            parent: downloadsButton
        }
    }

    OnDemand {
        id: viewMenu

        sourceComponent: DMenu {
            id: menu

            parent: viewButton

            Repeater {
                model: root.views

                MenuAction {
                    required property var modelData
                    required property int index

                    text: modelData.label
                    iconName: modelData.icon
                    shortcutText: "Ctrl+" + (index + 1)
                    checked: root.view === modelData
                    onClicked: {
                        root.viewChosen(modelData.key);
                        menu.close();
                        root.leaveRequested();
                    }
                }
            }

            DMenuDivider {}

            Repeater {
                model: [["name", I18n.tr("Sort by name")], ["recent", I18n.tr("Sort by last played")], ["playtime", I18n.tr("Sort by playtime")], ["added", I18n.tr("Sort by recently added")]]

                MenuAction {
                    required property var modelData

                    text: modelData[1]
                    checked: SettingsData.sortBy === modelData[0]
                    onClicked: {
                        SettingsData.sortBy = modelData[0];
                        menu.close();
                    }
                }
            }

            DMenuDivider {
                visible: root.canChoosePlatform
            }

            Repeater {
                model: root.canChoosePlatform ? [["", I18n.tr("Linux and Windows")], ["linux", I18n.tr("Only Linux")], ["windows", I18n.tr("Only Windows")]] : []

                MenuAction {
                    required property var modelData

                    text: modelData[1]
                    checked: root.platform === modelData[0]
                    onClicked: {
                        root.platformChosen(modelData[0]);
                        menu.close();
                    }
                }
            }
        }
    }

    OnDemand {
        id: addMenu

        sourceComponent: DMenu {
            parent: addButton

            MenuAction {
                text: I18n.tr("Linux game")
                logo: "\uf17c"
                onClicked: {
                    addMenu.item.close();
                    root.addRequested("");
                }
            }

            MenuAction {
                text: I18n.tr("Windows game")
                logo: "\uf17a"
                onClicked: {
                    addMenu.item.close();
                    root.addRequested("windows");
                }
            }

            MenuAction {
                text: I18n.tr("Game installer")
                iconName: "install_desktop"
                onClicked: {
                    addMenu.item.close();
                    root.installRequested();
                }
            }

            DMenuDivider {}

            MenuAction {
                text: I18n.tr("Import games")
                iconName: "create_new_folder"
                onClicked: {
                    addMenu.item.close();
                    root.importRequested();
                }
            }
        }
    }
}
