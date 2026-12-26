import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    required property var windowControls
    property var targetWindow: null
    readonly property bool isHandleLayout: !SettingsData.windowTitleBars && SettingsData.windowLayout === "handle"
    readonly property real handleTopInset: isHandleLayout ? 16 : 0

    implicitHeight: Math.max(header.implicitHeight, backRow.implicitHeight + header.verticalPadding + header.bottomPadding + (isHandleLayout ? 0 : 12)) + handleTopInset
    bottomLeftRadius: Theme.cornerRadiusL
    bottomRightRadius: Theme.cornerRadiusL
    color: Theme.withAlpha(Theme.cardSurface, 0.90)
    border.color: Theme.withAlpha(Theme.outlineVariant, 0.25)
    border.width: 1

    DWindowHeader {
        id: header
        anchors.fill: parent
        anchors.topMargin: root.handleTopInset
        verticalPadding: root.isHandleLayout ? 4 : Style.windowChromeInset
        bottomPadding: root.isHandleLayout ? 10 : Style.windowChromeInset
        controls: root.windowControls
        showWindowButtons: SettingsData.windowTitleBars || (SettingsData.windowLayout || "integrated") === "integrated"
        title: VideoService.currentFileName || "DUX Video Player"
        onCloseRequested: {
            if (SettingsData.closeBehavior === "quit") {
                Qt.quit();
            } else {
                root.targetWindow?.close();
            }
        }
    }

    // Leading Back pill button (matches gallery viewer header)
    Rectangle {
        id: backBtn
        anchors.left: parent.left
        anchors.leftMargin: header.edgeInset
        y: root.handleTopInset + header.verticalPadding + Math.max(0, (Style.windowButtonSize - height) / 2)
        implicitWidth: backRow.implicitWidth + Theme.spacingM * 2
        implicitHeight: Style.buttonHeightXS
        readonly property bool isHovered: backHover.hovered || backMouse.containsMouse
        radius: (isHovered || backMouse.pressed) ? height / 2 : 6
        color: isHovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
        border.width: 1
        border.color: isHovered ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
        scale: backMouse.pressed ? 0.94 : (isHovered ? 1.05 : 1.0)

        Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Row {
            id: backRow
            anchors.centerIn: parent
            spacing: Style.spacingXS
            DIcon { name: "arrow_back"; size: 16; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
            StyledText { text: "Back"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
        }

        HoverHandler { id: backHover }
        MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.minimizeToMiniPlayer() }
    }

    // Trailing segmented action buttons (Open, Info, Lock, Settings)
    RowLayout {
        id: trailingRow
        anchors.right: parent.right
        anchors.rightMargin: Math.max(header.buttonsReserve, header.edgeInset)
        y: root.handleTopInset + header.verticalPadding + Math.max(0, (Style.windowButtonSize - height) / 2)
        spacing: 4
        readonly property real outerR: Style.buttonHeightXS / 2
        readonly property real innerR: 6

        Rectangle {
            id: openBtn
            implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
            topLeftRadius: trailingRow.outerR; bottomLeftRadius: trailingRow.outerR
            topRightRadius: (openHover.hovered || openMouse.containsMouse) ? trailingRow.outerR : trailingRow.innerR
            bottomRightRadius: (openHover.hovered || openMouse.containsMouse) ? trailingRow.outerR : trailingRow.innerR
            color: (openHover.hovered || openMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1; border.color: (openHover.hovered || openMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            DIcon { anchors.centerIn: parent; name: "folder_open"; size: 16; color: (openHover.hovered || openMouse.containsMouse) ? Theme.primary : Theme.surfaceText }
            HoverHandler { id: openHover }
            MouseArea { id: openMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.openFileDialog() }
            DTooltipHost { target: openBtn; hoverArea: openMouse; text: "Open Video (O)"; side: "bottom" }
        }

        Rectangle {
            id: lockBtn
            implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
            radius: (VideoService.uiLocked || lockHover.hovered || lockMouse.containsMouse) ? trailingRow.outerR : trailingRow.innerR
            color: (VideoService.uiLocked || lockHover.hovered || lockMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1; border.color: (VideoService.uiLocked || lockHover.hovered || lockMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            DIcon { anchors.centerIn: parent; name: VideoService.uiLocked ? "lock" : "lock_open"; filled: VideoService.uiLocked; size: 16; color: (VideoService.uiLocked || lockHover.hovered || lockMouse.containsMouse) ? Theme.primary : Theme.surfaceText }
            HoverHandler { id: lockHover }
            MouseArea { id: lockMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.toggleLockUI() }
            DTooltipHost { target: lockBtn; hoverArea: lockMouse; text: "Lock Controls (L)"; side: "bottom" }
        }

        Rectangle {
            id: infoBtn
            implicitWidth: Style.buttonHeightXS; implicitHeight: Style.buttonHeightXS
            topLeftRadius: (VideoService.inspectorOpen || infoHover.hovered || infoMouse.containsMouse) ? trailingRow.outerR : trailingRow.innerR
            bottomLeftRadius: (VideoService.inspectorOpen || infoHover.hovered || infoMouse.containsMouse) ? trailingRow.outerR : trailingRow.innerR
            topRightRadius: trailingRow.outerR; bottomRightRadius: trailingRow.outerR
            color: (VideoService.inspectorOpen || infoHover.hovered || infoMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1; border.color: (VideoService.inspectorOpen || infoHover.hovered || infoMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            DIcon { anchors.centerIn: parent; name: "info"; filled: VideoService.inspectorOpen; size: 16; color: (VideoService.inspectorOpen || infoHover.hovered || infoMouse.containsMouse) ? Theme.primary : Theme.surfaceText }
            HoverHandler { id: infoHover }
            MouseArea { id: infoMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: VideoService.toggleInspector() }
            DTooltipHost { target: infoBtn; hoverArea: infoMouse; text: "Media Info (I)"; side: "bottom" }
        }
    }
}
