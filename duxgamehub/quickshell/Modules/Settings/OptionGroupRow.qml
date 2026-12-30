import qs.Common
import qs.Widgets

// A button group bound to one setting; options are [value, label] pairs.
SettingsButtonGroupRow {
    property var options: []

    model: options.map(option => option[1])
    currentIndex: Math.max(0, options.findIndex(option => option[0] === SettingsData[settingKey]))
    onSelectionChanged: (idx, sel) => {
        if (sel && idx >= 0 && idx < options.length)
            SettingsData.set(settingKey, options[idx][0]);
    }
}
