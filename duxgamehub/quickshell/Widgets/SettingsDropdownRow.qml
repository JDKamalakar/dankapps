import QtQuick
import qs.Common
import qs.DCommon.Widgets

SettingsRow {
    id: root

    property string text: ""
    property string description: ""
    property string currentValue: ""
    property var optionValues: []
    property alias options: dropdown.options
    property alias enableFuzzySearch: dropdown.enableFuzzySearch
    property alias maxPopupHeight: dropdown.maxPopupHeight
    property alias dropdownWidth: dropdown.dropdownWidth

    readonly property bool _usesValues: optionValues && optionValues.length > 0 && optionValues.length === options.length

    signal valueChanged(string value)

    function _labelFor(val) {
        if (!_usesValues)
            return val;
        const idx = optionValues.indexOf(val);
        return idx >= 0 ? options[idx] : (options[0] ?? val);
    }

    function _valueFor(label) {
        if (!_usesValues)
            return label;
        const idx = options.indexOf(label);
        return idx >= 0 ? optionValues[idx] : label;
    }

    title: text
    subtitle: description
    onCurrentValueChanged: dropdown.currentValue = _labelFor(currentValue)

    DDropdown {
        id: dropdown
        enabled: root.enabled
        backgroundColor: SettingsMetrics.controlSurface
        Accessible.name: root.text
        Accessible.description: root.description + (root.description ? " · " : "") + root.currentValue
        width: Math.min(dropdownWidth, root.width - SettingsMetrics.rowPaddingH * 2)
        Component.onCompleted: currentValue = root._labelFor(root.currentValue)
        onValueChanged: label => root.valueChanged(root._valueFor(label))
    }
}
