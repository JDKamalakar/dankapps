pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Environment variables as animated first/mid/last segmented name=value pairs.
Column {
    id: root

    readonly property bool valid: {
        revision;
        for (let i = 0; i < rows.count; i++) {
            if (faulty(rows.get(i)))
                return false;
        }
        return true;
    }
    property string emptyText: ""
    property int revision: 0

    function faulty(row) {
        return row.name === "" ? row.value !== "" : !/^[A-Za-z_][A-Za-z0-9_]*$/.test(row.name);
    }

    function load(env) {
        rows.clear();
        for (const name in env)
            rows.append({
                "name": name,
                "value": env[name]
            });
        revision++;
    }

    function collect() {
        const env = {};
        for (let i = 0; i < rows.count; i++) {
            const row = rows.get(i);
            if (row.name !== "")
                env[row.name] = row.value;
        }
        return env;
    }

    function add() {
        rows.append({
            "name": "",
            "value": ""
        });
        revision++;
        Qt.callLater(() => {
            const item = repeater.itemAt(rows.count - 1);
            if (item)
                item.focusName();
        });
    }

    spacing: Theme.spacingS

    ListModel {
        id: rows
    }

    Repeater {
        id: repeater

        model: rows

        Row {
            id: row

            required property int index
            required property string name
            required property string value
            readonly property bool bad: root.revision >= 0 && root.faulty(row)
            property bool removing: false

            function focusName() {
                nameInput.forceActiveFocus();
            }

            // A pasted NAME=value fills both fields.
            function rename(text) {
                const split = text.indexOf("=");
                if (split > 0) {
                    const val = text.slice(split + 1);
                    const key = text.slice(0, split).trim();
                    rows.setProperty(index, "value", val);
                    valueInput.text = val;
                    nameInput.text = key;
                    valueInput.forceActiveFocus();
                }
                rows.setProperty(index, "name", nameInput.text.trim());
                root.revision++;
            }

            function removeWithAnim() {
                if (removing) return;
                removing = true;
                removeAnim.start();
            }

            width: root.width
            height: 40
            spacing: 4
            opacity: 0
            transform: Translate { id: rowSlide; y: -8 }

            Component.onCompleted: enterAnim.start()

            ParallelAnimation {
                id: enterAnim
                NumberAnimation { target: row; property: "opacity"; from: 0; to: 1; duration: 190; easing.type: Easing.OutCubic }
                NumberAnimation { target: rowSlide; property: "y"; from: -8; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }

            SequentialAnimation {
                id: removeAnim
                ParallelAnimation {
                    NumberAnimation { target: row; property: "opacity"; to: 0; duration: 150; easing.type: Easing.InCubic }
                    NumberAnimation { target: rowSlide; property: "y"; to: -6; duration: 150; easing.type: Easing.InCubic }
                }
                ScriptAction {
                    script: {
                        if (row.index >= 0 && row.index < rows.count) {
                            rows.remove(row.index);
                            root.revision++;
                        }
                    }
                }
            }

            // FIRST: Name input (rounded left, small inner right)
            Rectangle {
                id: nameBox
                width: Math.round((row.width - removeBtn.width - row.spacing * 2) * 0.42)
                height: row.height
                topLeftRadius: 20
                bottomLeftRadius: 20
                topRightRadius: nameInput.activeFocus ? 14 : 5
                bottomRightRadius: nameInput.activeFocus ? 14 : 5
                color: Theme.withAlpha(Theme.surfaceContainer, 0.72)
                border.width: nameInput.activeFocus ? 2 : 1
                border.color: row.bad && nameInput.text !== "" ? Theme.error : (nameInput.activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.65))

                Behavior on topRightRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                StyledText {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("Name")
                    color: Theme.withAlpha(Theme.surfaceVariantText, 0.55)
                    font.pixelSize: Theme.fontSizeSmall
                    visible: nameInput.text === ""
                }

                TextInput {
                    id: nameInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.surfaceText
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    font.family: Theme.defaultFontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    clip: true
                    selectByMouse: true
                    activeFocusOnTab: true
                    text: row.name
                    onTextChanged: row.rename(text)
                }
            }

            // MID: Value input (small inner corners)
            Rectangle {
                id: valueBox
                width: row.width - nameBox.width - removeBtn.width - row.spacing * 2
                height: row.height
                topLeftRadius: valueInput.activeFocus ? 14 : 5
                bottomLeftRadius: valueInput.activeFocus ? 14 : 5
                topRightRadius: valueInput.activeFocus ? 14 : 5
                bottomRightRadius: valueInput.activeFocus ? 14 : 5
                color: Theme.withAlpha(Theme.surfaceContainer, 0.72)
                border.width: valueInput.activeFocus ? 2 : 1
                border.color: valueInput.activeFocus ? Theme.focusRingColor : Theme.withAlpha(Theme.outlineVariant, 0.65)

                Behavior on topLeftRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on topRightRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                StyledText {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("Value")
                    color: Theme.withAlpha(Theme.surfaceVariantText, 0.55)
                    font.pixelSize: Theme.fontSizeSmall
                    visible: valueInput.text === ""
                }

                TextInput {
                    id: valueInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.surfaceText
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.onPrimary
                    font.family: Theme.defaultFontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    clip: true
                    selectByMouse: true
                    activeFocusOnTab: true
                    text: row.value
                    onTextChanged: {
                        rows.setProperty(row.index, "value", text);
                        root.revision++;
                    }
                }
            }

            // LAST: Remove button (small inner left, rounded right)
            StyledButton {
                id: removeBtn
                width: 40
                height: row.height
                topLeftRadius: (hovered || visualFocus) ? 20 : 5
                bottomLeftRadius: (hovered || visualFocus) ? 20 : 5
                topRightRadius: 20
                bottomRightRadius: 20
                color: (hovered || visualFocus) ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.surfaceContainer, 0.72)
                border.width: visualFocus ? 2 : 1
                border.color: visualFocus ? Theme.focusRingColor : ((hovered) ? Theme.withAlpha(Theme.error, 0.55) : Theme.withAlpha(Theme.outlineVariant, 0.65))
                onClicked: row.removeWithAnim()

                Behavior on topLeftRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 18
                    color: (removeBtn.hovered || removeBtn.visualFocus) ? Theme.error : Theme.surfaceVariantText
                }
            }
        }
    }

    StyledText {
        width: parent.width
        visible: rows.count === 0
        text: root.emptyText
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.Wrap
    }
}
