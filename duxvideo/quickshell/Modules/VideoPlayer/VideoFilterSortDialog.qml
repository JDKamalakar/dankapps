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
    property string dateFilter: "all"
    property string sortOrder: "newest"
    property int gridItemSize: 184
    property bool groupByDate: false
    property bool includeHidden: false

    signal dateFilterSelected(string val)
    signal sortOrderSelected(string val)
    signal itemSizeSelected(int val)
    signal groupByDateToggled(bool val)
    signal includeHiddenToggled(bool val)
    signal resetRequested()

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
    implicitHeight: Math.min(680, cardContent.implicitHeight + 48)
    minimumSize: Qt.size(980, implicitHeight)
    maximumSize: Qt.size(980, implicitHeight)
    color: Theme.windowSurface
    surfaceFormat.opaque: false
    visible: false

    onClosed: opened = false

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
                        readonly property bool canReset: root.dateFilter !== "all" || root.sortOrder !== "newest" || root.gridItemSize !== 280 || root.groupByDate || root.includeHidden || SettingsData.thumbnailAspectRatio !== "rectangle"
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
                            onClicked: root.resetRequested()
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
                            iconName: "calendar_today"
                            text: "Date added"
                            options: ["All", "Today", "7d", "30d"]
                            currentValue: root.dateFilter === "today" ? "Today" : (root.dateFilter === "7d" ? "7d" : (root.dateFilter === "30d" ? "30d" : "All"))
                            onValueChanged: val => root.dateFilterSelected(val.toLowerCase())
                        }

                        SettingsToggleRow {
                            iconName: "visibility"
                            text: "Include hidden files"
                            checked: root.includeHidden
                            onToggled: val => root.includeHiddenToggled(val)
                        }
                    }

                    SettingsCard {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        title: "Sort & Layout"
                        iconName: "sort"

                        SettingsDropdownRow {
                            iconName: "swap_vert"
                            text: "Sort order"
                            options: ["Newest", "Oldest", "A-Z", "Z-A"]
                            currentValue: root.sortOrder === "oldest" ? "Oldest" : (root.sortOrder === "az" ? "A-Z" : (root.sortOrder === "za" ? "Z-A" : "Newest"))
                            onValueChanged: val => {
                                const map = { "Newest": "newest", "Oldest": "oldest", "A-Z": "az", "Z-A": "za" };
                                root.sortOrderSelected(map[val] || "newest");
                            }
                        }

                        SettingsSliderRow {
                            iconName: "photo_size_select_large"
                            text: "Thumbnail size"
                            unit: " px"
                            showValuePill: false
                            showStops: true
                            minimum: 120
                            maximum: 280
                            step: 16
                            value: root.gridItemSize
                            onSliderValueChanged: v => root.itemSizeSelected(v)
                        }

                        SettingsToggleRow {
                            iconName: "date_range"
                            text: "Group by date"
                            checked: root.groupByDate
                            onToggled: val => root.groupByDateToggled(val)
                        }

                        SettingsButtonGroupRow {
                            iconName: "aspect_ratio"
                            text: "Aspect ratio"
                            forceInline: true
                            model: ["Square", "Rectangle"]
                            currentIndex: SettingsData.thumbnailAspectRatio === "rectangle" ? 1 : 0
                            onSelectionChanged: (idx, sel) => {
                                if (!sel) return;
                                SettingsData.thumbnailAspectRatio = idx === 1 ? "rectangle" : "square";
                            }
                        }
                    }
                }
            }
        }
    }
}
