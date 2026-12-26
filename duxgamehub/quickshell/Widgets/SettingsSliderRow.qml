import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets

SettingsRow {
    id: root

    property string text: ""
    property string description: ""
    property string minimumLabel: ""
    property string displayValueOverride: ""
    property bool showValuePill: true
    property bool editableValue: showValuePill
    property string valueAboveAdd: ""
    property real value: 0
    property alias minimum: slider.minimum
    property alias maximum: slider.maximum
    property alias step: slider.step
    property alias showStops: slider.showStops
    property alias unit: slider.unit
    property alias decimals: slider.decimals

    readonly property bool atMinimum: minimumLabel !== "" && slider.value === slider.minimum
    readonly property int stepAmount: Math.max(1, step)
    readonly property real valueScale: decimals > 0 ? Math.pow(10, decimals) : 1
    readonly property string displayValue: displayValueOverride !== ""
        ? displayValueOverride
        : (atMinimum
            ? minimumLabel
            : (decimals > 0 ? (slider.value / valueScale).toFixed(decimals) : slider.value.toString()) + unit)

    signal sliderValueChanged(int newValue)

    function nudge(direction) {
        const next = Math.max(minimum, Math.min(maximum, slider.value + direction * stepAmount));
        if (next === slider.value)
            return;
        slider.value = next;
        sliderValueChanged(next);
    }

    function commitEdit(rawText) {
        const cleanText = rawText.replace(/[^0-9.-]/g, "").trim();
        const parsed = root.decimals > 0 ? parseFloat(cleanText) : parseInt(cleanText, 10);
        if (!isNaN(parsed)) {
            let scaled = Math.round(parsed * root.valueScale);
            if (root.step > 1)
                scaled = root.minimum + Math.round((scaled - root.minimum) / root.step) * root.step;
            const clamped = Math.max(root.minimum, Math.min(root.maximum, scaled));
            if (clamped !== slider.value) {
                slider.value = clamped;
                root.sliderValueChanged(clamped);
            }
        }
        topValue.editing = false;
        valInput.focus = false;
    }

    title: text
    subtitle: description
    onValueChanged: slider.value = Math.round(value)

    Item {
        id: topValue
        property bool editing: false
        implicitWidth: Math.max(valueLabel.implicitWidth + Theme.spacingS * 2, editing ? 72 : 0)
        implicitHeight: Math.max(valueLabel.implicitHeight + Theme.spacingXXS * 2, 26)
        width: implicitWidth
        height: implicitHeight
        opacity: root.enabled ? 1.0 : 0.45

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: topValue.editing
                ? Theme.surfaceContainerHighest
                : (valueHover.hovered && root.editableValue ? Theme.withAlpha(Theme.primary, 0.12) : "transparent")
            border.width: topValue.editing ? 1 : 0
            border.color: Theme.primary

            Behavior on color {
                enabled: Theme.animationsEnabled
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        StyledText {
            id: valueLabel
            anchors.centerIn: parent
            visible: !topValue.editing
            text: root.displayValue
            color: (valueHover.hovered && root.editableValue) ? Theme.primary : Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium

            Behavior on color {
                enabled: Theme.animationsEnabled
                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        HoverHandler {
            id: valueHover
            enabled: root.enabled && root.editableValue && !topValue.editing
            cursorShape: root.editableValue ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        MouseArea {
            anchors.fill: parent
            visible: root.editableValue && !topValue.editing
            enabled: root.enabled && root.editableValue
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                topValue.editing = true;
                valInput.text = root.decimals > 0
                    ? (slider.value / root.valueScale).toFixed(root.decimals)
                    : slider.value.toString();
                valInput.forceActiveFocus();
                valInput.selectAll();
            }
        }

        TextInput {
            id: valInput
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingS
            anchors.rightMargin: Theme.spacingS
            visible: topValue.editing
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            enabled: root.enabled && root.editableValue
            selectByMouse: true

            Keys.onEscapePressed: {
                topValue.editing = false;
                valInput.focus = false;
            }

            onActiveFocusChanged: {
                if (!activeFocus && topValue.editing)
                    root.commitEdit(text);
            }

            onAccepted: root.commitEdit(text)
        }
    }

    body: RowLayout {
        width: parent.width
        spacing: Theme.spacingM

        DActionButton {
            buttonSize: Theme.iconButtonSize
            iconName: "remove"
            Accessible.name: I18n.tr("Decrease", "slider row step down button")
            iconSize: Theme.iconSizeMedium
            iconColor: Theme.surfaceVariantText
            enabled: root.enabled && slider.value > slider.minimum
            Layout.alignment: Qt.AlignVCenter
            onClicked: root.nudge(-1)
        }

        DSlider {
            id: slider
            Accessible.name: root.text
            Accessible.description: root.description
            size: "s"
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            enabled: root.enabled
            wheelEnabled: false
            showValue: false
            Component.onCompleted: value = Math.round(root.value)
            onSliderValueChanged: newValue => root.sliderValueChanged(newValue)
        }

        Item {
            implicitWidth: addBtn.implicitWidth
            implicitHeight: addBtn.implicitHeight
            Layout.alignment: Qt.AlignVCenter

            StyledText {
                visible: root.valueAboveAdd !== ""
                text: root.valueAboveAdd
                font.pixelSize: Theme.fontSizeSmall - 2
                font.weight: Font.Medium
                color: Theme.surfaceVariantText
                anchors.horizontalCenter: addBtn.horizontalCenter
                anchors.bottom: addBtn.top
                anchors.bottomMargin: -4
            }

            DActionButton {
                id: addBtn
                buttonSize: Theme.iconButtonSize
                iconName: "add"
                Accessible.name: I18n.tr("Increase", "slider row step up button")
                iconSize: Theme.iconSizeMedium
                iconColor: Theme.surfaceVariantText
                enabled: root.enabled && slider.value < slider.maximum
                onClicked: root.nudge(1)
            }
        }
    }
}
