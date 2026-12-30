import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

Item {
    id: root

    property int currentIndex: 0
    property int highlightIndex: -1
    property var matchCounts: []
    property bool fieldOnly: false
    property alias query: searchField.text

    signal tabSelected(int index)
    signal searchAccepted

    function focusSearch() {
        searchField.forceActiveFocus();
    }

    function clearSearch() {
        if (searchField.text === "")
            return false;
        searchField.text = "";
        return true;
    }

    function tabOrder() {
        return [11].concat(groups.reduce((all, group) => all.concat(group.map(tab => tab.index)), []));
    }

    function moveHighlight(delta) {
        const order = tabOrder();
        let position = order.indexOf(highlightIndex);
        if (position < 0)
            position = order.indexOf(currentIndex);
        highlightIndex = order[(position + delta + order.length) % order.length];
    }

    function selectHighlighted() {
        if (highlightIndex < 0)
            return false;
        tabSelected(highlightIndex);
        highlightIndex = -1;
        return true;
    }

    function clearHighlight() {
        if (highlightIndex < 0)
            return false;
        highlightIndex = -1;
        return true;
    }

    readonly property var groups: [[
            {
                accent: "blue",
                index: 0,
                label: I18n.tr("Library"),
                hint: I18n.tr("View, folders and locations"),
                icon: "grid_view"
            },
            {
                accent: "blue",
                index: 8,
                label: I18n.tr("Artwork & Metadata"),
                hint: I18n.tr("SteamGridDB, IGDB, HLTB, RAWG, PSN & Steam"),
                icon: "auto_awesome"
            },
            {
                accent: "blue",
                index: 9,
                label: I18n.tr("Stores"),
                hint: I18n.tr("Epic, GOG, Amazon, itch.io, ZOOM, Humble"),
                icon: "storefront"
            },
            {
                accent: "blue",
                index: 2,
                label: I18n.tr("Backups"),
                hint: I18n.tr("Your library and game saves"),
                icon: "backup"
            }
        ], [
            {
                accent: "blue",
                index: 3,
                label: I18n.tr("Runners"),
                hint: I18n.tr("Wine and Proton for Windows games"),
                icon: "wine_bar"
            },
            {
                accent: "blue",
                index: 4,
                label: I18n.tr("Controls"),
                hint: I18n.tr("Gamepad and keyboard shortcuts"),
                icon: "stadia_controller"
            },
            {
                accent: "blue",
                index: 10,
                label: I18n.tr("Fullscreen"),
                hint: I18n.tr("Startup, carousel fade and filters"),
                icon: "fullscreen"
            }
        ], [
            {
                accent: "blue",
                index: 5,
                label: I18n.tr("System"),
                hint: I18n.tr("Dependencies, window and logs"),
                icon: "memory"
            },
            {
                accent: "blue",
                index: 6,
                label: I18n.tr("Appearance"),
                hint: I18n.tr("Theme, title bar and motion"),
                icon: "palette"
            },
            {
                accent: "purple",
                index: 7,
                label: I18n.tr("About"),
                hint: I18n.tr("Version, folders and credits"),
                icon: "info"
            }
        ]]

    implicitWidth: SettingsMetrics.sidebarWidth
    implicitHeight: fieldOnly ? searchField.height + navColumn.padding * 2 : 0

    DFlickable {
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: navColumn.height

        Column {
            id: navColumn
            width: parent.width
            padding: SettingsMetrics.paneMargin
            spacing: SettingsMetrics.sidebarGroupGap

            Item {
                width: navColumn.width - navColumn.padding * 2
                height: searchField.height + SettingsMetrics.searchBarGap - navColumn.spacing

                DSearchField {
                    id: searchField

                    width: parent.width
                    placeholderText: I18n.tr("Search settings")
                    onAccepted: root.searchAccepted()

                    PadButton {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Gamepad.hinting && searchField.text === ""
                        button: "search"
                        tint: Theme.surfaceVariantText
                    }
                }
            }

            // Separate Profile Banner Pill Card (matches AppMenu sidebar)
            Rectangle {
                id: profilePillCard
                visible: !root.fieldOnly
                width: navColumn.width - navColumn.padding * 2
                height: 76
                topLeftRadius: height / 2
                bottomLeftRadius: height / 2
                topRightRadius: root.currentIndex === 11 || profilePillMouse.containsMouse ? height / 2 : Theme.cornerRadiusM
                bottomRightRadius: topRightRadius
                clip: true
                color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)
                border.width: (root.highlightIndex === 11 && Gamepad.inUse) ? Theme.currentRingWidth : 1
                border.color: (root.highlightIndex === 11 && Gamepad.inUse) ? Theme.focusRingColor : (root.currentIndex === 11 ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.4))

                Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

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
                            return (b.startsWith("/") || b.startsWith("file://")) ? Paths.fileUrl(b) : Qt.resolvedUrl("../../Assets/profile/" + b);
                        }
                        fillMode: Image.PreserveAspectCrop
                        opacity: 0.72
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.withAlpha("#000000", 0.58) }
                            GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.18) }
                        }
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: Theme.spacingM
                    spacing: Theme.spacingS

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 60
                        height: 60
                        radius: 30
                        color: Theme.surfaceContainerHighest
                        clip: true
                        border.width: 2
                        border.color: Theme.withAlpha("#ffffff", 0.4)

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
                        width: parent.width - 80
                        spacing: 2

                        StyledText {
                            width: parent.width
                            text: SettingsData.profileName || I18n.tr("Player")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Bold
                            color: "#ffffff"
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: (SettingsData.profileBadge || "PRO") !== ""
                            width: profBadgeLbl.implicitWidth + 10
                            height: 16
                            radius: 4
                            color: Theme.withAlpha("#000000", 0.5)

                            StyledText {
                                id: profBadgeLbl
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
                    id: profilePillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.highlightIndex = -1;
                        root.tabSelected(11);
                    }
                }
            }

            // Clean spacer below profile pill card
            Item {
                visible: !root.fieldOnly
                width: 1
                height: Theme.spacingXS
            }

            Repeater {
                model: root.fieldOnly ? [] : root.groups

                Column {
                    id: groupColumn
                    required property var modelData
                    width: navColumn.width - navColumn.padding * 2
                    spacing: Theme.groupedListGap

                    Repeater {
                        model: groupColumn.modelData

                        SettingsSidebarItem {
                            required property var modelData
                            required property int index
                            width: groupColumn.width
                            iconName: modelData.icon
                            title: modelData.label
                            hint: modelData.hint
                            accent: modelData.accent
                            active: root.currentIndex === modelData.index
                            highlighted: root.highlightIndex === modelData.index
                            matchCount: root.matchCounts[modelData.index] ?? -1
                            isFirstInGroup: index === 0
                            isLastInGroup: index === groupColumn.modelData.length - 1
                            onActiveFocusChanged: {
                                if (activeFocus)
                                    root.highlightIndex = modelData.index;
                            }
                            Keys.onReturnPressed: event => event.accepted = root.selectHighlighted()
                            Keys.onEnterPressed: event => event.accepted = root.selectHighlighted()
                            Keys.onSpacePressed: event => event.accepted = root.selectHighlighted()
                            onClicked: {
                                root.highlightIndex = -1;
                                root.tabSelected(modelData.index);
                            }
                        }
                    }
                }
            }
        }
    }
}
