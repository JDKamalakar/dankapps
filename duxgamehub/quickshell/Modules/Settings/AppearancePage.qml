pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.Widgets

SettingsPage {
    id: root

    // Reuse the exact shared DUX Appearance card (Theme, Color source, Custom JSON picker,
    // Typography family/mono/display, Motion duration, Focus Ring, Window layout, Opacity, Sidebar style)
    SettingsAppearanceCard {
        width: parent.width
    }

    SettingsCard {
        iconName: "schedule"
        title: I18n.tr("Dates and times")

        OptionDropdownRow {
            iconName: "calendar_today"
            text: I18n.tr("Date format")
            description: SettingsData.follows(settingKey) ? I18n.tr("Follows Dux Shell") : ""
            keywords: "date time format clock"
            settingKey: "dateFormat"
            choices: {
                const today = new Date();
                const shown = (key, pattern) => [key, I18n.tr("%1 (%2)").arg(pattern).arg(today.toLocaleDateString(Qt.locale(), Games.datePatterns[key]))];
                return [["locale", I18n.tr("Language default (%1)").arg(today.toLocaleDateString(Qt.locale(), Locale.ShortFormat))], shown("dmy", "DD/MM/YYYY"), shown("mdy", "MM/DD/YYYY"), shown("iso", "YYYY-MM-DD"), shown("dMonY", "D MMM YYYY"), shown("monDY", "MMM D, YYYY"), ["relative", I18n.tr("Today, Yesterday, then the weekday")], ["isoSeconds", I18n.tr("YYYY-MM-DD with seconds")]];
            }
        }

        OptionDropdownRow {
            iconName: "access_time"
            text: I18n.tr("Time format")
            description: SettingsData.follows(settingKey) ? I18n.tr("Follows Dux Shell") : I18n.tr("ISO dates are always 24-hour")
            keywords: "time clock 24 12 hour am pm"
            settingKey: "clockFormat"
            choices: {
                const now = new Date();
                const shown = (key, name) => [key, I18n.tr("%1 (%2)").arg(name).arg(now.toLocaleTimeString(Qt.locale(), Games.timePatterns[key]))];
                return [["auto", I18n.tr("Language default (%1)").arg(now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat))], shown("24h", I18n.tr("24-hour")), shown("12h", I18n.tr("12-hour")), shown("24hSeconds", I18n.tr("24-hour with seconds")), shown("12hSeconds", I18n.tr("12-hour with seconds"))];
            }
        }
    }
}
