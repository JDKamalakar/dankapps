pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

SettingsPage {
    id: root

    property bool choosing: false
    property bool nonGamesEnabled: true
    property var nonGameItems: []
    property bool showingNonGames: false
    property string nonGameFilter: ""

    readonly property var filteredNonGames: {
        const q = nonGameFilter.trim().toLowerCase();
        if (q === "")
            return nonGameItems;
        return nonGameItems.filter(it => (it.name || "").toLowerCase().includes(q) || (it.store || "").toLowerCase().includes(q));
    }

    function refreshNonGames() {
        Backend.call("games.nonGames", {}, res => {
            if (!res || res.error)
                return;
            root.nonGamesEnabled = res.enabled === true;
            root.nonGameItems = res.items || [];
            Games.autoHideNonGames = root.nonGamesEnabled;
        });
    }

    Component.onCompleted: refreshNonGames()

    function chooseFolder() {
        choosing = true;
        Games.call("dialog.open", {
            "title": I18n.tr("Choose a games folder"),
            "dir": SettingsData.gamesFolders[0] ?? "",
            "folder": true
        }, result => {
            if (result.path)
                SettingsData.addGamesFolder(result.path);
        }, () => root.choosing = false);
    }

    SettingsCard {
        visible: !root.showingNonGames
        iconName: "grid_view"
        title: I18n.tr("Library")

        OptionDropdownRow {
            iconName: "view_module"
            text: I18n.tr("View")
            keywords: "layout grid covers banners icons list carousel"
            settingKey: "viewMode"
            choices: [["cover", I18n.tr("Covers")], ["banner", I18n.tr("Banners")], ["icon", I18n.tr("Icons")], ["list", I18n.tr("List")], ["carousel", I18n.tr("Carousel")]]
        }

        OptionDropdownRow {
            iconName: "dock_to_right"
            text: I18n.tr("Game details")
            description: I18n.tr("Open game details in a slide-in sidebar or fullscreen view")
            keywords: "details panel sidebar fullscreen split view"
            settingKey: "detailViewMode"
            choices: [["sidebar", I18n.tr("Sidebar")], ["fullscreen", I18n.tr("Fullscreen")]]
        }

        SettingsRow {
            iconName: "extension"
            title: I18n.tr("Show DLC")
            subtitle: I18n.tr("Show owned & unowned DLC picker next to Install")
            keywords: "dlc expansion addon downloadable content"

            DToggle {
                hideText: true
                checked: SettingsData.showDlc
                onToggled: on => SettingsData.set("showDlc", on)
            }
        }

        OptionDropdownRow {
            iconName: "sort"
            text: I18n.tr("Sort by")
            keywords: "order sorting"
            settingKey: "sortBy"
            choices: [["name", I18n.tr("Name")], ["recent", I18n.tr("Last played")], ["playtime", I18n.tr("Playtime")], ["added", I18n.tr("Recently added")]]
        }

        OptionDropdownRow {
            iconName: "filter_list"
            text: I18n.tr("Default filter on launch")
            description: I18n.tr("Category shown when opening in desktop mode")
            keywords: "default filter launch startup category desktop"
            settingKey: "defaultFilterDesktop"
            choices: {
                const list = [
                    ["wrapped", I18n.tr("Home")],
                    ["", I18n.tr("All Games")],
                    ["installed", I18n.tr("Installed")],
                    ["favorites", I18n.tr("Favorites")],
                    ["store:steam", "Steam"],
                    ["store:epic", "Epic"],
                    ["store:gog", "GOG"],
                    ["store:amazon", "Amazon"],
                    ["store:ubisoft", "Ubisoft"],
                    ["store:ea", "EA"],
                    ["store:battlenet", "Battle.net"],
                    ["store:psn", "PlayStation"],
                    ["store:itchio", "itch.io"],
                    ["store:zoom", "ZOOM"],
                    ["store:humble", "Humble"]
                ];
                for (const name of Games.collections)
                    list.push(["in:" + name, name]);
                return list;
            }
        }

        SliderRow {
            iconName: "photo_size_select_large"
            text: I18n.tr("Artwork size")
            description: I18n.tr("Applies to every view")
            keywords: "cover tile zoom scale"
            settingKey: "coverWidth"
            minimum: Theme.coverWidthMin
            maximum: Theme.coverWidthMax
            step: Theme.coverWidthStep
            showStops: true
            unit: "px"
        }
    }
    SettingsCard {
        visible: !root.showingNonGames
        iconName: "folder"
        title: I18n.tr("Games folders")

        Repeater {
            model: SettingsData.gamesFolders

            SettingsRow {
                id: folder

                required property string modelData

                iconName: "folder"
                title: Paths.shortenHome(modelData)
                keywords: "games folder directory import path location"

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Theme.iconButtonSize
                    iconName: "close"
                    tooltipText: I18n.tr("Remove folder")
                    onClicked: SettingsData.removeGamesFolder(folder.modelData)
                }
            }
        }

        SettingsRow {
            clickable: !root.choosing
            showChevron: true
            iconName: "create_new_folder"
            title: I18n.tr("Add a folder")
            subtitle: I18n.tr("Import games looks through these folders")
            keywords: "games folder directory import path location"
            onClicked: root.chooseFolder()
        }
    }

    SettingsCard {
        visible: !root.showingNonGames
        iconName: "folder_open"
        title: I18n.tr("Default locations")

        LocationRow {
            title: I18n.tr("Installed games")
            iconName: "install_desktop"
            settingKey: "installDir"
            usual: SettingsData.usualInstallDir
        }

        LocationRow {
            title: I18n.tr("Windows prefixes")
            iconName: "folder_special"
            settingKey: "prefixesDir"
            usual: Paths.dataDir + "/prefixes"
        }

        LocationRow {
            title: I18n.tr("Proton builds")
            iconName: "deployed_code"
            settingKey: "runnersDir"
            usual: Paths.dataDir + "/runners"
        }
    }

    SettingsCard {
        visible: !root.showingNonGames
        iconName: "visibility_off"
        title: I18n.tr("Non-game entries")

        SettingsRow {
            iconName: "visibility_off"
            title: I18n.tr("Auto-hide non-game entries")
            subtitle: I18n.tr("%1 detected — hides UE plugins, tools, DLC & extras from workers and library").arg(root.nonGameItems.length)

            Row {
                spacing: Theme.spacingS
                DButton {
                    variant: "tonal"
                    text: I18n.tr("Rescan")
                    iconName: "refresh"
                    onClicked: Backend.call("games.rescanNonGames", {}, () => root.refreshNonGames())
                }
                DToggle {
                    hideText: true
                    checked: root.nonGamesEnabled
                    onToggled: on => Backend.call("games.setAutoHideNonGames", { "enabled": on }, () => root.refreshNonGames())
                }
            }
        }

        SettingsRow {
            clickable: true
            iconName: "list"
            title: I18n.tr("View detected non-games (%1)").arg(root.nonGameItems.length)
            subtitle: I18n.tr("Open list to inspect or restore entries back to your library")
            showChevron: true
            onClicked: {
                root.nonGameFilter = "";
                root.showingNonGames = true;
            }
        }
    }

    // Dedicated sub-page listing all detected non-game entries
    SettingsCard {
        visible: root.showingNonGames
        iconName: "extension"
        title: I18n.tr("Detected non-game entries (%1)").arg(root.nonGameItems.length)

        SettingsRow {
            iconName: "arrow_back"
            title: I18n.tr("Back to Library settings")
            clickable: true
            onClicked: root.showingNonGames = false

            DButton {
                variant: "tonal"
                text: I18n.tr("Rescan")
                iconName: "refresh"
                onClicked: Backend.call("games.rescanNonGames", {}, () => root.refreshNonGames())
            }
        }

        SettingsRow {
            iconName: "search"
            title: I18n.tr("Filter")

            DTextField {
                width: 240
                outlined: true
                text: root.nonGameFilter
                placeholderText: I18n.tr("Search name or store…")
                onTextEdited: root.nonGameFilter = text
            }
        }

        Repeater {
            model: root.filteredNonGames

            SettingsRow {
                required property var modelData
                iconName: "extension"
                title: modelData.name
                subtitle: String(modelData.store || "").toUpperCase()

                DButton {
                    variant: "tonal"
                    buttonHeight: 30
                    text: I18n.tr("Restore")
                    onClicked: Backend.call("games.unmarkNonGame", { "id": modelData.id }, () => root.refreshNonGames())
                }
            }
        }
    }
}
