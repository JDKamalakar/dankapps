import qs.Common
import qs.Widgets

// A dropdown bound to one setting; options are [value, label] pairs.
SettingsDropdownRow {
    property var choices: []

    dropdownWidth: SettingsMetrics.dropdownWidth
    options: choices.map(choice => choice[1])
    currentValue: (choices.find(choice => choice[0] === SettingsData[settingKey]) ?? choices[0])[1]
    onValueChanged: label => SettingsData.set(settingKey, choices.find(choice => choice[1] === label)[0])
}
