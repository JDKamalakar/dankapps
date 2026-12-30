import qs.Common
import qs.Widgets

SettingsToggleRow {
    checked: SettingsData[settingKey] === true
    onToggled: checked => SettingsData.set(settingKey, checked)
}
