import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Common
import qs.DCommon.Widgets

FloatingWindow {
    id: root

    property bool opened: false

    function open() {
        opened = true;
        visible = true;
        focusRoot.forceActiveFocus();
    }

    function close() {
        opened = false;
        visible = false;
    }

    title: "Filter & Sort Settings"
    implicitWidth: 980
    implicitHeight: Math.min(680, cardContent.implicitHeight + 40)
    minimumSize: Qt.size(980, implicitHeight)
    maximumSize: Qt.size(980, implicitHeight)
    color: Theme.windowSurface
    surfaceFormat.opaque: false
    visible: false

    onClosed: hideCleanup()

    function hideCleanup() {
        opened = false;
    }

    WindowBlur {
        targetWindow: root
        blurEnabled: Theme.translucentWindows
        blurWidth: root.width
        blurHeight: root.height
    }

    FocusScope {
        id: focusRoot
        anchors.fill: parent
        focus: true
        onActiveFocusChanged: {
            if (!activeFocus && root.opened) {
                root.close();
            }
        }

        Keys.onEscapePressed: event => {
            root.close();
            event.accepted = true;
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.windowRadius
            color: Theme.foregroundColor(Theme.surfaceContainerHigh, true)
            border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeCard)
            border.width: Style.outlineWidth

            ColumnLayout {
                id: cardContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 20
                spacing: Theme.spacingM

                // Header
                RowLayout {
                    Layout.fillWidth: true

                    DIcon {
                        name: "filter_list"
                        size: Style.iconSizeMedium
                        color: Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Filter & Sort"
                        font.pixelSize: Theme.fontSizeLarge + 2
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                    }

                    Rectangle {
                        readonly property bool canReset: ImageService.hasActiveFilters || ImageService.filterIncludeHidden || (ImageService.galleryZoomLevel || 3) !== 3
                        enabled: canReset
                        opacity: canReset ? 1.0 : 0.4
                        implicitWidth: resetBtnRow.implicitWidth + Theme.spacingM * 2
                        implicitHeight: Style.buttonHeightXS
                        radius: (canReset && (resetMouse.containsMouse || resetMouse.pressed)) ? height / 2 : (Theme.cornerRadiusS ?? 8)
                        color: (canReset && resetMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.2) : Theme.surfaceContainerHighest
                        border.width: 1
                        border.color: (canReset && resetMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                        Behavior on radius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        Behavior on color { DColorAnim { duration: Theme.shortDuration } }

                        Row {
                            id: resetBtnRow
                            anchors.centerIn: parent
                            spacing: 4
                            DIcon { name: "restart_alt"; size: 15; color: (parent.parent.canReset && resetMouse.containsMouse) ? Theme.primary : Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Reset"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: (parent.parent.canReset && resetMouse.containsMouse) ? Theme.primary : Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        }

                        MouseArea {
                            id: resetMouse
                            anchors.fill: parent
                            enabled: parent.canReset
                            hoverEnabled: parent.canReset
                            cursorShape: parent.canReset ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                ImageService.filterMediaType = "All";
                                ImageService.filterDateAdded = "All";
                                ImageService.filterSortOrder = "Newest first";
                                ImageService.filterIncludeHidden = false;
                                ImageService.galleryZoomLevel = 3;
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingM

                    SettingsCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        title: "Filter"
                        iconName: "filter_alt"

                    SettingsDropdownRow {
                        iconName: "perm_media"
                        text: "Media type"
                        options: ["All", "Images", "Videos", "GIFs"]
                        currentValue: {
                            if (ImageService.filterMediaType === "Images" || ImageService.filterMediaType === "Images only") return "Images";
                            if (ImageService.filterMediaType === "Videos") return "Videos";
                            if (ImageService.filterMediaType === "GIFs" || ImageService.filterMediaType === "GIFs / Animations") return "GIFs";
                            return "All";
                        }
                        onValueChanged: val => {
                            ImageService.filterMediaType = val;
                        }
                    }

                    SettingsDropdownRow {
                        iconName: "calendar_today"
                        text: "Date added"
                        options: ["All", "Today", "7 days", "30 days", "1 year"]
                        currentValue: {
                            if (ImageService.filterDateAdded === "Today") return "Today";
                            if (ImageService.filterDateAdded === "7 days" || ImageService.filterDateAdded === "Last 7 days") return "7 days";
                            if (ImageService.filterDateAdded === "30 days" || ImageService.filterDateAdded === "Last 30 days") return "30 days";
                            if (ImageService.filterDateAdded === "1 year" || ImageService.filterDateAdded === "This year") return "1 year";
                            return "All";
                        }
                        onValueChanged: val => {
                            ImageService.filterDateAdded = val;
                        }
                    }

                    SettingsToggleRow {
                        iconName: "visibility"
                        text: "Include hidden files"
                        checked: ImageService.filterIncludeHidden
                        onToggled: val => ImageService.filterIncludeHidden = val
                    }
                }

                    SettingsCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        title: "Sort & Layout"
                        iconName: "sort"

                    SettingsButtonGroupRow {
                        iconName: "swap_vert"
                        text: "Sort order"
                        model: ["Newest", "Oldest", "A-Z", "Z-A"]
                        currentIndex: {
                            if (ImageService.filterSortOrder.indexOf("Oldest") !== -1) return 1;
                            if (ImageService.filterSortOrder.indexOf("A-Z") !== -1 && ImageService.filterSortOrder.indexOf("Z-A") === -1) return 2;
                            if (ImageService.filterSortOrder.indexOf("Z-A") !== -1) return 3;
                            return 0;
                        }
                        onSelectionChanged: (index, selected) => {
                            if (!selected) return;
                            if (index === 1) ImageService.filterSortOrder = "Oldest first";
                            else if (index === 2) ImageService.filterSortOrder = "Name (A-Z)";
                            else if (index === 3) ImageService.filterSortOrder = "Name (Z-A)";
                            else ImageService.filterSortOrder = "Newest first";
                        }
                    }

                    SettingsSliderRow {
                        iconName: "photo_size_select_large"
                        text: "Thumbnail size"
                        trailingBadge: {
                            const labels = ["Extra Small", "Small", "Medium", "Large", "Extra Large"];
                            return labels[Math.max(0, Math.min(4, (ImageService.galleryZoomLevel || 3) - 1))];
                        }
                        showValuePill: false
                        showStops: true
                        minimum: 10
                        maximum: 50
                        step: 10
                        value: (ImageService.galleryZoomLevel || 3) * 10
                        onSliderValueChanged: v => ImageService.galleryZoomLevel = Math.round(v / 10)
                    }
                    }
                }
            }
        }
    }
}
