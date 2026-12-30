pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

SettingsPage {
    id: root

    readonly property var collectionIconChoices: [
        "folder", "star", "favorite", "sports_esports", "bolt", "shield",
        "rocket_launch", "bookmark", "auto_awesome", "local_fire_department",
        "music_note", "trophy"
    ]

    readonly property var baseFilterEntries: {
        const list = [
            { "key": "", "label": I18n.tr("All Games"), "icon": "sports_esports", "isCollection": false },
            { "key": "installed", "label": I18n.tr("Installed"), "icon": "download_done", "isCollection": false },
            { "key": "favorites", "label": I18n.tr("Favorites"), "icon": "star", "isCollection": false }
        ];
        const stores = [
            ["steam", "Steam", "sports_esports"],
            ["epic", "Epic", "bolt"],
            ["gog", "GOG", "videogame_asset"],
            ["amazon", "Amazon", "redeem"],
            ["ubisoft", "Ubisoft", "shield"],
            ["ea", "EA", "sports"],
            ["battlenet", "Battle.net", "sports_esports"],
            ["psn", "PlayStation", "sports_esports"],
            ["itchio", "itch.io", "extension"],
            ["zoom", "ZOOM", "album"],
            ["humble", "Humble", "inventory_2"]
        ];
        for (const st of stores)
            list.push({ "key": "store:" + st[0], "label": st[1], "icon": st[2], "isCollection": false });
        for (const name of Games.allCollections)
            list.push({ "key": "in:" + name, "label": name, "collectionName": name, "icon": SettingsData.collectionIcon(name), "isCollection": true, "isCustom": !Games.isPresetCollection(name) });
        list.push({ "key": "hidden", "label": I18n.tr("Hidden"), "icon": "visibility_off", "isCollection": false });
        list.push({ "key": "wrapped", "label": I18n.tr("Home"), "icon": "home", "isCollection": false });
        return list;
    }

    readonly property var orderedFilters: {
        const saved = Array.from(SettingsData.filterOrder || []);
        const byKey = {};
        for (const e of baseFilterEntries)
            byKey[e.key] = e;
        const out = [];
        for (const k of saved) {
            if (byKey[k]) {
                out.push(byKey[k]);
                delete byKey[k];
            }
        }
        for (const e of baseFilterEntries) {
            if (byKey[e.key])
                out.push(e);
        }
        return out;
    }

    property int dragFromIndex: -1
    property int dragTargetIndex: -1
    property string pickingCollection: ""

    function moveFilter(fromIdx, toIdx) {
        if (fromIdx === toIdx || fromIdx < 0 || toIdx < 0)
            return;
        const keys = orderedFilters.map(e => e.key);
        if (fromIdx >= keys.length || toIdx >= keys.length)
            return;
        const moved = keys.splice(fromIdx, 1)[0];
        keys.splice(toIdx, 0, moved);
        SettingsData.filterOrder = keys;
    }

    SettingsCard {
        iconName: "rocket_launch"
        title: I18n.tr("Startup")

        ToggleRow {
            iconName: "fullscreen"
            text: I18n.tr("Open in fullscreen")
            description: I18n.tr("F11 toggles fullscreen")
            keywords: "full screen start launch maximize"
            settingKey: "startFullscreen"
        }

        OptionDropdownRow {
            iconName: "filter_list"
            text: I18n.tr("Default filter on launch")
            description: I18n.tr("Category shown when opening in fullscreen mode")
            keywords: "default filter launch startup category fullscreen"
            settingKey: "defaultFilterFullscreen"
            choices: root.orderedFilters.map(e => [e.key, e.label])
        }
    }

    SettingsCard {
        iconName: "view_carousel"
        title: I18n.tr("Carousel")

        SliderRow {
            iconName: "gradient"
            text: I18n.tr("Artwork darkening")
            description: I18n.tr("Controls how dark the gradient fade is behind the hero artwork")
            keywords: "carousel backdrop artwork gradient dim darken fade opacity bottom"
            settingKey: "carouselDimming"
            minimum: 0
            maximum: 100
            step: 5
            unit: "%"
        }

        SliderRow {
            iconName: "contrast"
            text: I18n.tr("Popup backdrop")
            description: I18n.tr("Controls how dark the dim layer is behind popups and modals")
            keywords: "popup modal dialog backdrop scrim dim darken"
            settingKey: "popupBackdropDim"
            minimum: 0
            maximum: 100
            step: 5
            unit: "%"
        }

        SliderRow {
            iconName: "opacity"
            text: I18n.tr("Unfocused card fade")
            description: I18n.tr("Controls how much unfocused game cards fade in the carousel")
            keywords: "carousel fade dim unfocused opacity cards cover"
            settingKey: "carouselUnfocusedDim"
            minimum: 0
            maximum: 80
            step: 5
            unit: "%"
        }
        ToggleRow {
            iconName: "dashboard"
            text: I18n.tr("Solaris-style detail panel")
            description: I18n.tr("Use the two-card Solaris layout with cover, stat boxes, achievements, media preview and HowLongToBeat strip")
            keywords: "solaris detail panel layout hltb achievements"
            settingKey: "solarisDetailPanel"
        }

        ToggleRow {
            iconName: "schedule"
            text: I18n.tr("Show clock in fullscreen")
            description: I18n.tr("Displays a live clock pill in the fullscreen top bar")
            keywords: "clock time fullscreen bar"
            settingKey: "showFullscreenClock"
        }

        ToggleRow {
            iconName: "timer"
            text: I18n.tr("Show seconds in clock")
            description: I18n.tr("Include seconds in the fullscreen clock pill")
            keywords: "clock seconds time fullscreen"
            settingKey: "fullscreenClockSeconds"
        }
    }

    SettingsCard {
        iconName: "filter_alt"
        title: I18n.tr("Filters")

        ToggleRow {
            iconName: "download_done"
            text: I18n.tr("Show Installed filter")
            description: I18n.tr("Shows an Installed filter in the sidebar and fullscreen filter bar")
            keywords: "installed filter sidebar fullscreen"
            settingKey: "showInstalledFilter"
        }

        ToggleRow {
            iconName: "storefront"
            text: I18n.tr("Show platform & store filters")
            description: I18n.tr("Shows Steam, Epic, GOG, Battle.net and other store filters in the sidebar and fullscreen filter bar")
            keywords: "platform store steam epic gog battlenet filter sidebar fullscreen"
            settingKey: "showPlatformFilters"
        }

        ToggleRow {
            iconName: "collections_bookmark"
            text: I18n.tr("Show collections filter")
            description: I18n.tr("Shows Completed, 100% Completion, Playing and custom collections in the sidebar and fullscreen filter bar")
            keywords: "collections filter completed playing trophy sidebar fullscreen"
            settingKey: "showCollectionFilters"
        }

        ToggleRow {
            iconName: "volume_up"
            text: I18n.tr("UI navigation sounds")
            description: I18n.tr("Plays Solaris navigation, activation and game detail sound effects")
            keywords: "sound audio sfx navigation click"
            settingKey: "uiSoundsEnabled"
        }
    }

    SettingsCard {
        iconName: "reorder"
        title: I18n.tr("Filter order & collection icons")

        Column {
            id: filterListCol
            width: parent.width
            spacing: Theme.groupedListGap ?? 4

            Repeater {
                model: root.orderedFilters

                Column {
                    id: filterWrapper
                    required property var modelData
                    required property int index
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === root.orderedFilters.length - 1
                    readonly property bool isDragging: root.dragFromIndex === index
                    readonly property bool pickerOpen: modelData.isCollection && root.pickingCollection === modelData.collectionName

                    width: filterListCol.width
                    spacing: Theme.spacingXS

                    Rectangle {
                        id: filterRow
                        width: parent.width
                        height: 46
                        topLeftRadius: filterWrapper.isFirst ? (Theme.groupedListOuterRadius ?? 16) : (Theme.groupedListInnerRadius ?? 4)
                        topRightRadius: topLeftRadius
                        bottomLeftRadius: (filterWrapper.isLast && !filterWrapper.pickerOpen) ? (Theme.groupedListOuterRadius ?? 16) : (Theme.groupedListInnerRadius ?? 4)
                        bottomRightRadius: bottomLeftRadius
                        color: filterWrapper.isDragging
                            ? Theme.withAlpha(Theme.primary, 0.22)
                            : (Theme.foregroundColor(Theme.surfaceContainerHigh, true))
                        border.width: root.dragTargetIndex === filterWrapper.index && root.dragFromIndex !== -1 && root.dragFromIndex !== filterWrapper.index ? 2 : 0
                        border.color: Theme.primary

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            spacing: Theme.spacingM

                            Item {
                                width: 24
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter

                                DIcon {
                                    anchors.centerIn: parent
                                    name: "drag_indicator"
                                    size: 18
                                    color: Theme.surfaceVariantText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.SizeVerCursor
                                    preventStealing: true
                                    property real startY: 0
                                    onPressed: mouse => {
                                        startY = mapToItem(filterListCol, mouse.x, mouse.y).y;
                                        root.dragFromIndex = filterWrapper.index;
                                        root.dragTargetIndex = filterWrapper.index;
                                    }
                                    onPositionChanged: mouse => {
                                        if (root.dragFromIndex < 0)
                                            return;
                                        const curY = mapToItem(filterListCol, mouse.x, mouse.y).y;
                                        const rowStep = filterRow.height + (Theme.groupedListGap ?? 4);
                                        const delta = Math.round((curY - startY) / rowStep);
                                        root.dragTargetIndex = Math.max(0, Math.min(root.orderedFilters.length - 1, root.dragFromIndex + delta));
                                    }
                                    onReleased: {
                                        if (root.dragFromIndex >= 0 && root.dragTargetIndex >= 0 && root.dragFromIndex !== root.dragTargetIndex)
                                            root.moveFilter(root.dragFromIndex, root.dragTargetIndex);
                                        root.dragFromIndex = -1;
                                        root.dragTargetIndex = -1;
                                    }
                                    onCanceled: {
                                        root.dragFromIndex = -1;
                                        root.dragTargetIndex = -1;
                                    }
                                }
                            }

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: filterWrapper.modelData.isCollection ? SettingsData.collectionIcon(filterWrapper.modelData.collectionName) : filterWrapper.modelData.icon
                                size: 18
                                color: Theme.primary
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - 24 - 18 - Theme.spacingM * 3 - (filterWrapper.modelData.isCollection ? 76 : 0))
                                text: filterWrapper.modelData.label + (filterWrapper.modelData.isCollection ? (" · " + I18n.tr("Collection")) : "")
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                            }

                            DButton {
                                visible: filterWrapper.modelData.isCollection
                                anchors.verticalCenter: parent.verticalCenter
                                variant: filterWrapper.pickerOpen ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                text: I18n.tr("Icon")
                                onClicked: {
                                    root.pickingCollection = filterWrapper.pickerOpen ? "" : filterWrapper.modelData.collectionName;
                                }
                            }

                            DActionButton {
                                visible: filterWrapper.modelData.isCustom === true
                                anchors.verticalCenter: parent.verticalCenter
                                buttonSize: Theme.buttonHeightXS
                                iconSize: 16
                                iconName: "delete"
                                iconColor: Theme.error
                                tooltipText: I18n.tr("Delete collection")
                                onClicked: Games.deleteCollection(filterWrapper.modelData.collectionName)
                            }
                        }
                    }

                    Flow {
                        visible: filterWrapper.pickerOpen
                        width: parent.width - Theme.spacingL * 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.spacingXS
                        topPadding: Theme.spacingXXS
                        bottomPadding: Theme.spacingXS

                        Repeater {
                            model: root.collectionIconChoices

                            Rectangle {
                                required property string modelData
                                readonly property bool chosen: SettingsData.collectionIcon(filterWrapper.modelData.collectionName) === modelData
                                width: 34
                                height: 34
                                radius: 17
                                color: chosen ? Theme.primary : Theme.surfaceContainerHigh

                                DIcon {
                                    anchors.centerIn: parent
                                    name: modelData
                                    size: 18
                                    color: chosen ? Theme.onPrimary : Theme.surfaceText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        SettingsData.setCollectionIcon(filterWrapper.modelData.collectionName, modelData);
                                        root.pickingCollection = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
