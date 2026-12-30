import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Modules.Settings as MSettings
import qs.Widgets

FloatingWindow {
    id: settingsModal

    property int currentTabIndex: 0
    property bool isCompactMode: width < SettingsMetrics.compactBreakpoint
    property bool menuVisible: false
    readonly property bool compactSearch: isCompactMode && menuVisible && content.searching

    signal tabChangedByUser(int index)
    signal hidden

    function show() {
        visible = true;
        if (!isCompactMode)
            sidebar.focusSearch();
    }

    function showTab(index) {
        if (typeof index === "number" && index >= 0)
            currentTabIndex = index;
        PluginService.settingsOpen = true;
        show();
    }

    function hide() {
        if (!visible && !PluginService.settingsOpen)
            return;
        visible = false;
        sidebar.clearSearch();
        PluginService.settingsOpen = false;
        hidden();
    }

    function reveal(page, row) {
        currentTabIndex = page;
        tabChangedByUser(page);
        sidebar.clearSearch();
        if (isCompactMode)
            menuVisible = false;
        content.revealRow(row);
    }

    onClosed: hide()

    WindowBlur {
        targetWindow: settingsModal
        blurEnabled: Theme.translucentWindows
        blurWidth: settingsModal.width
        blurHeight: settingsModal.height
    }

    title: I18n.tr("DUX Game Hub Settings")
    minimumSize: Qt.size(SettingsMetrics.windowMinWidth, SettingsMetrics.windowMinHeight)
    implicitWidth: screen ? Math.min(SettingsMetrics.windowWidth, screen.width - Theme.spacingXL * 2) : SettingsMetrics.windowWidth
    implicitHeight: screen ? Math.min(SettingsMetrics.windowHeight, screen.height - Theme.spacingXL * 2) : SettingsMetrics.windowHeight
    color: Theme.windowSurface
    surfaceFormat.opaque: false
    visible: false

    onIsCompactModeChanged: menuVisible = false

    Connections {
        target: PluginService
        function onSettingsOpenChanged() {
            if (PluginService.settingsOpen)
                settingsModal.show();
            else
                settingsModal.hide();
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: true

        readonly property bool isFloatingWindowSurface: true
        readonly property color surfaceColor: settingsModal.color

        LayoutMirroring.enabled: I18n.isRtl
        LayoutMirroring.childrenInherit: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Q && (event.modifiers & Qt.ControlModifier)) {
                settingsModal.hide();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                if (!sidebar.clearSearch() && !sidebar.clearHighlight())
                    settingsModal.hide();
                event.accepted = true;
                return;
            }
            if (contentScope.activeFocus || !sidebar.visible)
                return;
            switch (event.key) {
            case Qt.Key_Down:
            case Qt.Key_J:
                sidebar.moveHighlight(1);
                break;
            case Qt.Key_Up:
            case Qt.Key_K:
                sidebar.moveHighlight(-1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (!sidebar.selectHighlighted())
                    return;
                break;
            default:
                return;
            }
            event.accepted = true;
        }

        Column {
            anchors.fill: parent
            topPadding: windowDragHandleStrip.visible ? windowDragHandleStrip.height : ((header.integrated || !header.visible) ? 0 : header.height)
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

                MSettings.SettingsSidebar {
                    id: sidebar
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: settingsModal.compactSearch ? undefined : parent.bottom
                    height: settingsModal.compactSearch ? implicitHeight : undefined
                    width: settingsModal.isCompactMode ? parent.width : implicitWidth
                    visible: settingsModal.isCompactMode ? settingsModal.menuVisible : true
                    fieldOnly: settingsModal.compactSearch
                    currentIndex: settingsModal.currentTabIndex
                    matchCounts: content.matchCounts
                    onTabSelected: index => {
                        settingsModal.currentTabIndex = index;
                        settingsModal.tabChangedByUser(index);
                        sidebar.clearSearch();
                        if (settingsModal.isCompactMode)
                            settingsModal.menuVisible = false;
                    }
                    onSearchAccepted: content.pickFirst()
                }

                FocusScope {
                    id: contentScope

                    anchors.left: settingsModal.isCompactMode ? (settingsModal.menuVisible && !settingsModal.compactSearch ? sidebar.right : parent.left) : sidebar.right
                    anchors.leftMargin: settingsModal.isCompactMode ? 0 : Theme.spacingS
                    anchors.right: parent.right
                    anchors.rightMargin: settingsModal.isCompactMode ? 0 : Theme.spacingM
                    anchors.top: settingsModal.compactSearch ? sidebar.bottom : parent.top
                    anchors.topMargin: settingsModal.isCompactMode ? 0 : Theme.spacingS
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: settingsModal.isCompactMode ? 0 : Theme.spacingM

                    Rectangle {
                        anchors.fill: parent
                        radius: settingsModal.isCompactMode ? 0 : Theme.cornerRadiusXL
                        color: SettingsMetrics.paneColor
                        border.width: settingsModal.isCompactMode ? 0 : (Theme.layerOutlineWidth ?? 1)
                        border.color: Theme.outlineMedium
                        clip: true
                    }

                    MSettings.SettingsContent {
                        id: content

                        anchors.fill: parent
                        anchors.leftMargin: SettingsMetrics.panePadding
                        anchors.rightMargin: SettingsMetrics.panePadding
                        currentIndex: settingsModal.currentTabIndex
                        windowButtonsReserve: header.ownsPageHeader ? header.buttonsReserve : 0
                        windowDragControls: header.integrated && !header.compositorDecorated ? windowControls : null
                        searchQuery: sidebar.query
                        onResultPicked: (page, row) => settingsModal.reveal(page, row)
                        onBackRequested: settingsModal.hide()
                    }
                }
            }
        }

        // Thin Drag Handle Strip (when Compositor title bars are off and Window layout === "handle")
        Item {
            id: windowDragHandleStrip
            visible: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? 16 : 0
            z: 60

            HoverHandler {
                cursorShape: handleM.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            }

            MouseArea {
                id: handleM
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: windowControls.tryStartMove()
                onDoubleClicked: windowControls.tryToggleMaximize()
            }

            Rectangle {
                anchors.centerIn: parent
                width: 96
                height: 4
                radius: 2
                color: handleM.containsMouse ? Theme.primary : Theme.withAlpha(Theme.surfaceText, 0.45)
                Behavior on color {
                    enabled: Theme.animationsEnabled
                    ColorAnimation { duration: Style.shortDuration }
                }
            }
        }

        DWindowHeader {
            id: header

            readonly property bool layoutIntegrated: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated"
            readonly property bool integrated: !settingsModal.isCompactMode
            readonly property bool ownsPageHeader: integrated && !compositorDecorated && layoutIntegrated

            anchors.top: parent.top
            anchors.topMargin: windowDragHandleStrip.visible ? windowDragHandleStrip.height : 0
            anchors.right: parent.right
            width: integrated ? buttonsReserve : parent.width
            height: integrated ? content.pageHeaderHeight : implicitHeight
            buttonsOnly: integrated
            showWindowButtons: layoutIntegrated
            visible: layoutIntegrated && (!integrated || ownsPageHeader)
            controls: windowControls
            title: integrated ? "" : I18n.tr("Settings")
            onCloseRequested: settingsModal.hide()

            DActionButton {
                visible: settingsModal.isCompactMode
                iconName: "menu"
                buttonSize: Theme.buttonHeightXXS
                Accessible.name: I18n.tr("Menu")
                onClicked: settingsModal.menuVisible = !settingsModal.menuVisible
            }
        }

        Toast {
            anchors.fill: parent
            shown: settingsModal.visible
        }
    }

    FloatingWindowControls {
        id: windowControls
        targetWindow: settingsModal
    }
}
