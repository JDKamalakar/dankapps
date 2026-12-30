import QtQuick
import QtQuick.Controls
import qs.Common
import qs.DCommon.Widgets
import qs.Services

// The collections one game is in (presets + custom), styled cleanly to match GameMenu.
Popup {
    id: root

    property var game: null
    property int cursorIndex: 0

    signal newRequested(var game)
    signal used

    padding: Theme.spacingS
    width: 236
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    readonly property var menuEntries: {
        const list = [];
        for (const c of Games.allCollections) {
            list.push({ "kind": "toggle", "name": c, "icon": SettingsData.collectionIcon(c), "checked": Games.isIn(root.game, c), "danger": false });
        }
        const customs = Games.collections.filter(c => !Games.isPresetCollection(c));
        for (const c of customs) {
            list.push({ "kind": "delete", "name": c, "label": I18n.tr("Delete \"%1\"").arg(c), "icon": "delete", "checked": false, "danger": true });
        }
        list.push({ "kind": "new", "name": I18n.tr("New collection"), "icon": "add", "checked": false, "danger": false });
        return list;
    }

    function openAt(px, py) {
        const p = parent;
        if (p) {
            x = Math.max(Theme.spacingS, Math.min(px || (p.width - width) / 2, p.width - width - Theme.spacingS));
            y = Math.max(Theme.spacingS, Math.min(py || (p.height - implicitHeight) / 2, p.height - implicitHeight - Theme.spacingS));
        }
        cursorIndex = 0;
        open();
        contentItem.forceActiveFocus();
    }

    function activateEntry(idx) {
        const it = menuEntries[idx];
        if (!it) return;
        const g = root.game;
        used();
        if (it.kind === "toggle" && g) {
            Games.toggleCollection(g, it.name);
        } else if (it.kind === "delete") {
            close();
            Games.deleteCollection(it.name);
        } else if (it.kind === "new") {
            close();
            newRequested(g);
        }
        SoundService.playActivate();
    }

    background: Rectangle {
        radius: SettingsData.fsCornerRadius ?? (Theme.groupedListOuterRadius ?? 18)
        color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.84, (SettingsData.fsUiTransparency ?? 65) / 100))
        border.width: 1
        border.color: Theme.outlineMedium ?? Theme.outlineVariant
    }

    contentItem: Column {
        width: root.availableWidth
        spacing: Theme.groupedListGap ?? 4
        focus: true

        Keys.onUpPressed: event => {
            const n = root.menuEntries.length;
            if (n > 0) root.cursorIndex = (root.cursorIndex - 1 + n) % n;
            SoundService.playNav();
            event.accepted = true;
        }
        Keys.onDownPressed: event => {
            const n = root.menuEntries.length;
            if (n > 0) root.cursorIndex = (root.cursorIndex + 1) % n;
            SoundService.playNav();
            event.accepted = true;
        }
        Keys.onReturnPressed: event => { root.activateEntry(root.cursorIndex); event.accepted = true; }
        Keys.onSpacePressed: event => { root.activateEntry(root.cursorIndex); event.accepted = true; }
        Keys.onEscapePressed: event => { root.close(); event.accepted = true; }

        Repeater {
            model: root.menuEntries

            Rectangle {
                id: cmRow
                required property var modelData
                required property int index
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === root.menuEntries.length - 1
                readonly property real outerR: Theme.groupedListOuterRadius ?? 14
                readonly property real innerR: Theme.groupedListInnerRadius ?? 4
                readonly property bool hot: cmMouse.containsMouse || root.cursorIndex === index

                width: parent.width
                height: 36
                topLeftRadius: (isFirst || hot) ? outerR : innerR
                topRightRadius: (isFirst || hot) ? outerR : innerR
                bottomLeftRadius: (isLast || hot) ? outerR : innerR
                bottomRightRadius: (isLast || hot) ? outerR : innerR
                color: hot
                    ? (modelData.danger ? Theme.withAlpha(Theme.error, 0.22) : Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha))
                    : (modelData.checked ? Theme.withAlpha(Theme.primary, 0.16) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.55))
                border.width: root.cursorIndex === index ? 1.5 : 0
                border.color: modelData.danger ? Theme.error : Theme.focusRingColor

                Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 120 } }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    spacing: Theme.spacingS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: cmRow.modelData.icon
                        size: 16
                        color: cmRow.modelData.danger ? Theme.error : (cmRow.modelData.checked || cmRow.hot ? Theme.primary : Theme.surfaceVariantText)
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 16 - Theme.spacingS * 2 - (cmCheck.visible ? 22 : 0))
                        text: cmRow.modelData.label ?? cmRow.modelData.name
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: cmRow.hot || cmRow.modelData.checked ? Font.DemiBold : Font.Normal
                        color: cmRow.modelData.danger ? Theme.error : (cmRow.hot ? Theme.primary : Theme.surfaceText)
                        elide: Text.ElideRight
                    }

                    DIcon {
                        id: cmCheck
                        visible: cmRow.modelData.kind === "toggle" && cmRow.modelData.checked
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        size: 16
                        color: Theme.primary
                    }
                }

                MouseArea {
                    id: cmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.cursorIndex = cmRow.index
                    onClicked: root.activateEntry(cmRow.index)
                }
            }
        }
    }
}
