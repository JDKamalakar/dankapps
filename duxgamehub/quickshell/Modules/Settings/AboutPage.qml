import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

SettingsPage {
    DHeroCard {
        brand: "DUX Game Hub"
        caption: "dgamehub"
    }

    SettingsCard {
        iconName: "folder"
        title: I18n.tr("Folders")

        SettingsLinkRow {
            iconName: "sports_esports"
            title: I18n.tr("Library and artwork")
            subtitle: Paths.shortenHome(Paths.dataDir)
            keywords: "data path location"
            url: Paths.fileUrl(Paths.dataDir)
        }

        SettingsLinkRow {
            iconName: "settings"
            title: I18n.tr("Settings")
            subtitle: Paths.shortenHome(Paths.configDir)
            keywords: "config path location"
            url: Paths.fileUrl(Paths.configDir)
        }

        SettingsLinkRow {
            iconName: "description"
            title: I18n.tr("Game logs")
            subtitle: Paths.shortenHome(Paths.strip(Paths.stateDir))
            keywords: "log output error crash path"
            url: Paths.fileUrl(Paths.strip(Paths.stateDir))
        }
    }

    SettingsCard {
        iconName: "favorite"
        title: I18n.tr("Credits")

        SettingsLinkRow {
            iconName: "image"
            title: "SteamGridDB"
            subtitle: I18n.tr("Covers, banners, logos and icons")
            url: "https://www.steamgriddb.com"
        }

        SettingsLinkRow {
            iconName: "widgets"
            title: "Dux Labs"
            subtitle: I18n.tr("Interface, runtime and starter code")
            url: "https://github.com/duxlabs-dev"
        }
    }

    SettingsCard {
        iconName: "terminal"
        title: I18n.tr("Runtime")

        SettingsRow {
            iconName: "memory"
            title: RuntimeInfo.name
            trailingBadge: RuntimeInfo.version
        }

        SettingsRow {
            visible: RuntimeInfo.library !== ""
            iconName: "library_books"
            title: I18n.tr("Library")
            subtitle: RuntimeInfo.library
        }
    }

    SettingsCard {
        iconName: "dns"
        title: I18n.tr("Backend")

        SettingsRow {
            iconName: "tag"
            title: I18n.tr("Version")
            keywords: "release build"
            trailingBadge: Backend.version || "—"
        }

        SettingsRow {
            iconName: Backend.connected ? "check_circle" : "cloud_off"
            iconColor: Backend.connected ? Theme.success : Theme.error
            title: I18n.tr("Status")
            keywords: "connected offline socket"
            trailingBadge: Backend.connected ? I18n.tr("Connected") : I18n.tr("Offline")

            DBadge {
                color: Backend.connected ? Theme.success : Theme.error
            }
        }
    }

    StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: I18n.tr("MIT License")
        color: Theme.surfaceVariantText
    }
}
