pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets as AppWidgets

FocusScope {
    id: root

    required property var hostWindow
    required property FloatingWindowControls windowControls
    property real topInset: 0
    property int currentTabIndex: 0
    property bool menuVisible: false
    readonly property bool isCompactMode: width < SettingsMetrics.compactBreakpoint
    readonly property bool compactSearch: isCompactMode && menuVisible && content.searching
    readonly property bool isFloatingWindowSurface: true
    readonly property color surfaceColor: hostWindow.color

    readonly property Item page: content.scroller

    signal closeRequested
    signal windowCloseRequested

    function focusStart() {
        if (isCompactMode) {
            forceActiveFocus();
            return;
        }
        sidebar.focusSearch();
    }

    function focusSearch() {
        if (isCompactMode)
            menuVisible = true;
        sidebar.focusSearch();
    }

    function turnPage(delta) {
        const count = content.pageLabels.length;
        sidebar.clearSearch();
        currentTabIndex = (currentTabIndex + delta + count) % count;
        SoundService.playNav();
    }

    function clearSearch() {
        sidebar.clearSearch();
    }

    function reveal(page, row) {
        currentTabIndex = page;
        sidebar.clearSearch();
        if (isCompactMode)
            menuVisible = false;
        content.revealRow(row);
    }

    focus: true
    LayoutMirroring.enabled: I18n.isRtl
    LayoutMirroring.childrenInherit: true
    onIsCompactModeChanged: menuVisible = false

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (!sidebar.clearSearch() && !sidebar.clearHighlight()) {
                SoundService.playExitDetails();
                root.closeRequested();
            }
            event.accepted = true;
            return;
        }
        if (contentScope.activeFocus || !sidebar.visible)
            return;
        switch (event.key) {
        case Qt.Key_Down:
        case Qt.Key_J:
            sidebar.moveHighlight(1);
            SoundService.playNav();
            break;
        case Qt.Key_Up:
        case Qt.Key_K:
            sidebar.moveHighlight(-1);
            SoundService.playNav();
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (!sidebar.selectHighlighted())
                return;
            SoundService.playActivate();
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    Column {
        anchors.fill: parent
        topPadding: header.integrated ? root.topInset : (header.visible ? header.height : root.topInset)
        spacing: 0

        Item {
            width: parent.width
            height: parent.height - parent.topPadding
            clip: true

            Rectangle {
                anchors.fill: sidebar
                color: SettingsMetrics.sidebarColor
                visible: sidebar.visible && color.a > 0
            }

            SettingsSidebar {
                id: sidebar
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: root.compactSearch ? undefined : parent.bottom
                height: root.compactSearch ? implicitHeight : undefined
                width: root.isCompactMode ? parent.width : implicitWidth
                visible: root.isCompactMode ? root.menuVisible : true
                fieldOnly: root.compactSearch
                currentIndex: root.currentTabIndex
                matchCounts: content.matchCounts
                onTabSelected: index => {
                    root.currentTabIndex = index;
                    sidebar.clearSearch();
                    SoundService.playNav();
                    if (root.isCompactMode)
                        root.menuVisible = false;
                }
                onSearchAccepted: content.pickFirst()
            }

            FocusScope {
                id: contentScope

                anchors.left: root.isCompactMode ? (root.menuVisible && !root.compactSearch ? sidebar.right : parent.left) : sidebar.right
                anchors.leftMargin: root.isCompactMode ? 0 : Theme.spacingS
                anchors.right: parent.right
                anchors.rightMargin: root.isCompactMode ? 0 : Theme.spacingM
                anchors.top: root.compactSearch ? sidebar.bottom : parent.top
                anchors.topMargin: root.isCompactMode ? 0 : Theme.spacingM
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.isCompactMode ? 0 : Theme.spacingM

                Rectangle {
                    anchors.fill: parent
                    radius: root.isCompactMode ? 0 : Theme.cornerRadiusXL
                    color: SettingsMetrics.paneColor
                    border.width: Theme.layerOutlineWidth ?? 1
                    border.color: Theme.outlineMedium
                    clip: true

                    SettingsContent {
                        id: content

                        anchors.fill: parent
                        anchors.leftMargin: SettingsMetrics.panePadding
                        anchors.rightMargin: SettingsMetrics.panePadding
                        anchors.topMargin: Theme.spacingXS
                        anchors.bottomMargin: Theme.spacingXS
                        currentIndex: root.currentTabIndex
                        windowButtonsReserve: header.ownsPageHeader ? header.buttonsReserve : 0
                        windowDragControls: header.integrated && !header.compositorDecorated ? root.windowControls : null
                        searchQuery: sidebar.query
                        onResultPicked: (page, row) => root.reveal(page, row)
                        onBackRequested: root.closeRequested()
                        onClearSearchRequested: sidebar.clearSearch()
                    }
                }
            }
        }
    }

    DWindowHeader {
        id: header

        readonly property bool layoutIntegrated: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated"
        readonly property bool integrated: !root.isCompactMode
        readonly property bool ownsPageHeader: integrated && !compositorDecorated && layoutIntegrated

        anchors.top: parent.top
        anchors.topMargin: root.topInset
        anchors.right: parent.right
        width: integrated ? buttonsReserve : parent.width
        height: integrated ? Math.max(Theme.buttonHeightS + Theme.spacingS, content.pageHeaderHeight) : implicitHeight
        buttonsOnly: integrated
        showWindowButtons: layoutIntegrated
        visible: layoutIntegrated && (!integrated || ownsPageHeader)
        controls: root.windowControls
        title: integrated ? "" : I18n.tr("Settings")
        onCloseRequested: root.windowCloseRequested()

        DActionButton {
            visible: root.isCompactMode
            iconName: "menu"
            buttonSize: Theme.buttonHeightXXS
            Accessible.name: I18n.tr("Menu")
            onClicked: root.menuVisible = !root.menuVisible
        }
    }

    DWindowDragArea {
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.topInset
        controls: root.windowControls
    }

    Rectangle {
        visible: Gamepad.hinting
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spacingM
        anchors.horizontalCenter: parent.horizontalCenter
        height: 36
        width: hintsRow.implicitWidth + Theme.spacingL * 2
        radius: 18
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.92)
        border.width: 1
        border.color: Theme.withAlpha(Theme.outlineVariant, 0.4)
        z: 30

        Row {
            id: hintsRow
            anchors.centerIn: parent
            spacing: Theme.spacingL

            Row {
                spacing: 4
                AppWidgets.PadButton { button: "previous"; size: 18; anchors.verticalCenter: parent.verticalCenter }
                AppWidgets.PadButton { button: "next"; size: 18; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: I18n.tr("Tabs"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                spacing: 4
                AppWidgets.PadButton { button: "accept"; size: 18; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: I18n.tr("Select"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                spacing: 4
                AppWidgets.PadButton { button: "search"; size: 18; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: I18n.tr("Search"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                spacing: 4
                AppWidgets.PadButton { button: "back"; size: 18; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: I18n.tr("Back"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
