import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Common
import qs.DCommon.Widgets

FloatingWindow {
    id: root

    title: "Open with"
    visible: ImageService.openWithOpen
    color: Theme.windowSurface
    surfaceFormat.opaque: false
    implicitWidth: 580
    implicitHeight: 580
    minimumSize: Qt.size(580, 580)
    maximumSize: Qt.size(580, 580)

    onClosed: ImageService.openWithOpen = false

    WindowBlur {
        targetWindow: root
        blurEnabled: Theme.translucentWindows
        blurWidth: root.width
        blurHeight: root.height
    }

    property string selectedAppId: ""
    property var appsModel: []

    onVisibleChanged: {
        if (visible) {
            appsModel = [];
            selectedAppId = "";
            appSearchInput.text = "";
            focusRoot.forceActiveFocus();
            appSearchInput.forceActiveFocus();
            if (ImageService.openWithPaths && ImageService.openWithPaths.length > 0) {
                loadAppsProc.targetPath = ImageService.openWithPaths[0];
                loadAppsProc.running = true;
            }
        } else {
            ImageService.openWithOpen = false;
        }
    }

    Process {
        id: loadAppsProc
        property string targetPath: ""
        running: false
        command: [
            "sh", "-c",
            "mime=$(xdg-mime query filetype \"$1\" 2>/dev/null); " +
            "major=${mime%%/*}; " +
            "for f in /usr/share/applications/*.desktop ~/.local/share/applications/*.desktop; do " +
            "  [ -f \"$f\" ] || continue; " +
            "  grep -qiE \"MimeType=.*($mime|$major/\\*)\" \"$f\" 2>/dev/null || continue; " +
            "  name=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); " +
            "  icon=$(grep -m1 '^Icon=' \"$f\" | cut -d= -f2-); " +
            "  [ -n \"$name\" ] || continue; " +
            "  printf '%s\\t%s\\t%s\\n' \"$(basename \"$f\" .desktop)\" \"$name\" \"$icon\"; " +
            "done | sort -t$'\\t' -k2 -u",
            "sh", targetPath
        ]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split("\t");
                if (parts.length >= 2) {
                    root.appsModel = root.appsModel.concat([{ id: parts[0], name: parts[1], icon: parts[2] || "" }]);
                }
            }
        }
    }

    FocusScope {
        id: focusRoot
        anchors.fill: parent
        focus: true
        onActiveFocusChanged: {
            if (!activeFocus && ImageService.openWithOpen) {
                ImageService.openWithOpen = false;
            }
        }
        Keys.onEscapePressed: event => {
            ImageService.openWithOpen = false;
            event.accepted = true;
        }

        Rectangle {
            id: dialogCard
            anchors.fill: parent
            radius: Theme.windowRadius
            color: Theme.foregroundColor(Theme.surfaceContainerHigh, true)
            border.color: M3E.stroke(Theme.outlineVariant, M3E.strokeCard)
            border.width: Style.outlineWidth

            ColumnLayout {
                id: cardContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 20
                spacing: Theme.spacingM

        RowLayout {
            spacing: Theme.spacingS
            DIcon { name: "apps"; size: Theme.iconSizeMedium; color: Theme.primary }
            StyledText {
                text: "Open with"
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Theme.fontWeightBold
                color: Theme.surfaceText
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: appsCardCol.implicitHeight + Theme.spacingM * 2
            radius: Theme.cornerRadiusXL
            color: Theme.withAlpha(Theme.surfaceContainerLow, 0.45)
            border.width: 1
            border.color: Theme.outlineMedium ?? Theme.outlineVariant

            ColumnLayout {
                id: appsCardCol
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: height / 2
                color: Theme.foregroundColor(Theme.surfaceContainerHighest, true)
                border.width: 1
                border.color: appSearchInput.activeFocus ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingS
                    anchors.rightMargin: Theme.spacingS
                    spacing: Theme.spacingXS

                    DIcon { name: "search"; size: 16; color: Theme.surfaceVariantText }

                    TextInput {
                        id: appSearchInput
                        Layout.fillWidth: true
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        clip: true
                        selectByMouse: true

                        StyledText {
                            anchors.fill: parent
                            visible: appSearchInput.text === ""
                            text: "Search applications..."
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            ListView {
                id: appsListView
                Layout.fillWidth: true
                Layout.preferredHeight: 380
                clip: true
                spacing: 3
                readonly property real outerR: Theme.cornerRadiusL ?? 14
                readonly property real innerR: 4
                readonly property string searchQ: appSearchInput.text.trim().toLowerCase()
                readonly property int firstVisibleIdx: {
                    for (let i = 0; i < root.appsModel.length; i++) {
                        const a = root.appsModel[i];
                        if (!searchQ || a.name.toLowerCase().includes(searchQ) || a.id.toLowerCase().includes(searchQ)) return i;
                    }
                    return 0;
                }
                readonly property int lastVisibleIdx: {
                    for (let i = root.appsModel.length - 1; i >= 0; i--) {
                        const a = root.appsModel[i];
                        if (!searchQ || a.name.toLowerCase().includes(searchQ) || a.id.toLowerCase().includes(searchQ)) return i;
                    }
                    return root.appsModel.length - 1;
                }
                model: root.appsModel

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property string searchQ: appsListView.searchQ
                    readonly property bool matchesSearch: !searchQ || modelData.name.toLowerCase().includes(searchQ) || modelData.id.toLowerCase().includes(searchQ)
                    readonly property bool isFirst: index === appsListView.firstVisibleIdx
                    readonly property bool isLast: index === appsListView.lastVisibleIdx
                    readonly property bool isSelected: root.selectedAppId === modelData.id

                    width: ListView.view.width
                    height: matchesSearch ? 52 : 0
                    visible: height > 0
                    clip: true
                    opacity: matchesSearch ? 1.0 : 0.0
                    scale: matchesSearch ? (appMouse.pressed ? 0.98 : 1.0) : 0.9
                    topLeftRadius: (appMouse.containsMouse || isSelected) ? appsListView.outerR : (isFirst ? appsListView.outerR : appsListView.innerR)
                    topRightRadius: (appMouse.containsMouse || isSelected) ? appsListView.outerR : (isFirst ? appsListView.outerR : appsListView.innerR)
                    bottomLeftRadius: (appMouse.containsMouse || isSelected) ? appsListView.outerR : (isLast ? appsListView.outerR : appsListView.innerR)
                    bottomRightRadius: (appMouse.containsMouse || isSelected) ? appsListView.outerR : (isLast ? appsListView.outerR : appsListView.innerR)
                    color: isSelected ? Theme.withAlpha(Theme.primary, 0.25) : (appMouse.containsMouse ? Theme.withAlpha(Theme.surfaceContainerHighest, 0.65) : Theme.withAlpha(Theme.surfaceContainerHigh, 0.38))
                    border.width: 1
                    border.color: (isSelected || appMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
                    Behavior on color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                    Behavior on border.color { DColorAnim { duration: M3E.effectsFastMs; easing.bezierCurve: M3E.curveFastEffects } }
                    Behavior on scale { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingM
                        anchors.rightMargin: Theme.spacingM
                        spacing: Theme.spacingS

                        Item {
                            width: 26
                            height: 26

                            Image {
                                id: appIconImg
                                anchors.fill: parent
                                source: modelData.icon ? ("image://icon/" + modelData.icon) : ""
                                fillMode: Image.PreserveAspectFit
                                visible: status === Image.Ready
                            }

                            DIcon {
                                anchors.centerIn: parent
                                name: "apps"
                                size: 18
                                color: isSelected ? Theme.primary : Theme.surfaceVariantText
                                visible: appIconImg.status !== Image.Ready
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: modelData.name
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: isSelected ? Font.DemiBold : Font.Medium
                            color: isSelected ? Theme.primary : Theme.surfaceText
                            elide: Text.ElideRight
                        }

                        DIcon {
                            visible: isSelected
                            name: "check"
                            size: 16
                            color: Theme.primary
                        }
                    }

                    MouseArea {
                        id: appMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedAppId = modelData.id
                        onDoubleClicked: {
                            ImageService.openWithOpen = false;
                            const paths = ImageService.openWithPaths || [];
                            Quickshell.execDetached(["gtk-launch", modelData.id].concat(paths));
                        }
                    }
                }
            }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            readonly property real outerR: Style.buttonHeightS / 2
            readonly property real innerR: Theme.cornerRadiusS ?? 8

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Style.buttonHeightS
                topLeftRadius: parent.outerR
                bottomLeftRadius: parent.outerR
                topRightRadius: (cancelOpenWithMouse.containsMouse || cancelOpenWithMouse.pressed) ? parent.outerR : parent.innerR
                bottomRightRadius: (cancelOpenWithMouse.containsMouse || cancelOpenWithMouse.pressed) ? parent.outerR : parent.innerR
                color: cancelOpenWithMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                border.width: 1
                border.color: Theme.outlineMedium ?? Theme.outlineVariant

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: cancelOpenWithMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.openWithOpen = false
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Style.buttonHeightS
                enabled: root.selectedAppId !== ""
                opacity: enabled ? 1.0 : 0.45
                topLeftRadius: (confirmOpenWithMouse.containsMouse || confirmOpenWithMouse.pressed) ? parent.outerR : parent.innerR
                bottomLeftRadius: (confirmOpenWithMouse.containsMouse || confirmOpenWithMouse.pressed) ? parent.outerR : parent.innerR
                topRightRadius: parent.outerR
                bottomRightRadius: parent.outerR
                color: confirmOpenWithMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
                border.width: 1
                border.color: Theme.primary

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    DIcon { name: "open_in_new"; size: 15; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: "Open"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: confirmOpenWithMouse
                    anchors.fill: parent
                    enabled: root.selectedAppId !== ""
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        ImageService.openWithOpen = false;
                        const paths = ImageService.openWithPaths || [];
                        Quickshell.execDetached(["gtk-launch", root.selectedAppId].concat(paths));
                    }
                }
            }
            }
        }
        }
        }
    }
