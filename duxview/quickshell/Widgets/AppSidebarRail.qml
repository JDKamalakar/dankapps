import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets

ColumnLayout {
    id: root

    property var model: []
    property int currentIndex: -1
    signal activated(int index)

    readonly property string effectiveStyle: SettingsData.sidebarStyle || "beside"
    readonly property string densityMode: SettingsData.density || "comfortable"
    readonly property bool isSpacious: densityMode === "spacious"
    readonly property bool isCompact: densityMode === "compact" || densityMode === "dense"
    readonly property real railWidth: effectiveStyle === "icons_only"
        ? (isSpacious ? 76 : (isCompact ? 62 : 68))
        : (effectiveStyle === "below" ? (isSpacious ? 104 : Math.max(Style.navigationRailWidth, 88)) : (isSpacious ? 220 : (isCompact ? 180 : 200)))

    spacing: Theme.groupedListGap

    Repeater {
        model: root.model

        delegate: Rectangle {
            id: navItem

            required property var modelData
            required property int index

            property bool pointerFocused: false
            readonly property bool active: index === root.currentIndex
            readonly property bool showKeyboardFocus: SettingsData.focusRingEnabled && Theme.focusRingWidth > 0 && navItem.activeFocus && !navItem.pointerFocused
            onActiveFocusChanged: {
                if (!activeFocus)
                    pointerFocused = false;
            }

            readonly property bool isFirstInGroup: index === 0
            readonly property bool isLastInGroup: index === (root.model ? root.model.length - 1 : 0)
            readonly property string itemText: (modelData && modelData.text) ? modelData.text : ""
            readonly property string itemHint: (modelData && modelData.hint) ? modelData.hint : ""
            readonly property string itemIcon: (modelData && modelData.icon) ? modelData.icon : ""
            readonly property string itemIconUrl: (modelData && modelData.iconUrl) ? modelData.iconUrl : ""
            readonly property string itemActiveIconUrl: (modelData && modelData.activeIconUrl) ? modelData.activeIconUrl : itemIconUrl
            readonly property string resolvedIconUrl: active ? itemActiveIconUrl : itemIconUrl
            readonly property string itemAccent: (modelData && modelData.accent) ? modelData.accent : ""
            readonly property int badgeCount: (modelData && modelData.badgeCount !== undefined) ? modelData.badgeCount : 0

            readonly property color badgeColor: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)
            readonly property color glyphColor: Theme.primary

            readonly property real baseOuterRadius: Theme.groupedListOuterRadius ?? 16
            readonly property real baseInnerRadius: Theme.groupedListInnerRadius ?? 4
            readonly property real topRadius: (active || itemMouse.containsMouse || isFirstInGroup) ? baseOuterRadius : baseInnerRadius
            readonly property real bottomRadius: (active || itemMouse.containsMouse || isLastInGroup) ? baseOuterRadius : baseInnerRadius

            activeFocusOnTab: enabled
            Accessible.role: Accessible.Button
            Accessible.name: itemText
            Accessible.description: itemHint
            Accessible.onPressAction: root.activated(index)

            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Space:
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    root.activated(index);
                    event.accepted = true;
                    break;
                }
            }

            Layout.fillWidth: true
            Layout.preferredHeight: {
                if (root.effectiveStyle === "icons_only")
                    return root.isSpacious ? 56 : (root.isCompact ? 44 : 48);
                if (root.effectiveStyle === "below")
                    return root.isSpacious ? 74 : (root.isCompact ? 56 : 64);
                return Math.max(
                    root.isCompact ? 44 : (root.isSpacious ? 60 : (SettingsMetrics.navItemMinHeight ?? 54)),
                    besideTextCol.implicitHeight + Theme.spacingS * 2
                );
            }

            topLeftRadius: topRadius
            topRightRadius: topRadius
            bottomLeftRadius: bottomRadius
            bottomRightRadius: bottomRadius

            border.width: showKeyboardFocus ? Math.max(2, Theme.focusRingWidth) : 1
            border.color: showKeyboardFocus ? Theme.focusRingColor : (Theme.outlineMedium ?? Theme.outlineVariant)

            color: active
                ? (Theme.selectedContainer ?? SettingsMetrics.selectedRowColor)
                : SettingsMetrics.sidebarRowColor

            Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on border.color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color {
                enabled: Theme.animationsEnabled
                ColorAnimation {
                    duration: SettingsMetrics.fadeDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                }
            }

            // State layer
            Rectangle {
                anchors.fill: parent
                topLeftRadius: navItem.topRadius
                topRightRadius: navItem.topRadius
                bottomLeftRadius: navItem.bottomRadius
                bottomRightRadius: navItem.bottomRadius
                color: Theme.surfaceText
                opacity: itemMouse.pressed ? Theme.stateLayerPressed : (itemMouse.containsMouse ? Theme.stateLayerHover : 0)
                Behavior on opacity {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: SettingsMetrics.fadeDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                    }
                }
            }

            DRipple {
                id: ripple
                rippleColor: Theme.surfaceText
                topLeftRadius: navItem.topRadius
                topRightRadius: navItem.topRadius
                bottomLeftRadius: navItem.bottomRadius
                bottomRightRadius: navItem.bottomRadius
            }

            // Keyboard focus ring (inner crisp ring matching SettingsSidebarItem)
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.focusRingWidth / 2
                topLeftRadius: Math.max(0, navItem.topRadius - Theme.focusRingWidth / 2)
                topRightRadius: topLeftRadius
                bottomLeftRadius: Math.max(0, navItem.bottomRadius - Theme.focusRingWidth / 2)
                bottomRightRadius: bottomLeftRadius
                color: "transparent"
                border.width: Theme.focusRingWidth
                border.color: Theme.focusRingColor
                visible: navItem.showKeyboardFocus
            }

            // Icons Only layout
            Item {
                anchors.fill: parent
                visible: root.effectiveStyle === "icons_only"

                Rectangle {
                    anchors.centerIn: parent
                    width: SettingsMetrics.navIconSize ?? 36
                    height: SettingsMetrics.navIconSize ?? 36
                    radius: Theme.fullRadius(width, height)
                    color: navItem.badgeColor

                    Behavior on color {
                        enabled: Theme.animationsEnabled
                        ColorAnimation {
                            duration: SettingsMetrics.fadeDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }

                    Image {
                        id: iconsOnlyImg
                        anchors.centerIn: parent
                        width: Theme.iconSizeMedium
                        height: Theme.iconSizeMedium
                        source: navItem.resolvedIconUrl
                        sourceSize: Qt.size(width * 2, height * 2)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }
                    MultiEffect {
                        anchors.fill: iconsOnlyImg
                        source: iconsOnlyImg
                        colorization: 1.0
                        colorizationColor: navItem.glyphColor
                        visible: navItem.itemIconUrl !== ""
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: navItem.itemIcon
                        size: Theme.iconSizeMedium
                        color: navItem.glyphColor
                        filled: navItem.active
                        visible: navItem.itemIconUrl === ""
                    }
                }

                Rectangle {
                    visible: navItem.badgeCount > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 4
                    width: Math.max(16, badgeTextOnly.implicitWidth + 6)
                    height: 16
                    radius: 8
                    color: Theme.primary

                    StyledText {
                        id: badgeTextOnly
                        anchors.centerIn: parent
                        text: navItem.badgeCount > 99 ? "99+" : String(navItem.badgeCount)
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.onPrimary
                    }
                }
            }

            // Below Icons layout
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 8
                spacing: Theme.spacingXXS
                visible: root.effectiveStyle === "below"

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 32
                    implicitHeight: 32

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.fullRadius(width, height)
                        color: navItem.badgeColor

                        Image {
                            id: belowImg
                            anchors.centerIn: parent
                            width: Theme.iconSizeSmall + 4
                            height: Theme.iconSizeSmall + 4
                            source: navItem.resolvedIconUrl
                            sourceSize: Qt.size(width * 2, height * 2)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: false
                        }
                        MultiEffect {
                            anchors.fill: belowImg
                            source: belowImg
                            colorization: 1.0
                            colorizationColor: navItem.glyphColor
                            visible: navItem.itemIconUrl !== ""
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: navItem.itemIcon
                            size: Theme.iconSizeSmall + 2
                            color: navItem.glyphColor
                            filled: navItem.active
                            visible: navItem.itemIconUrl === ""
                        }
                    }

                    Rectangle {
                        visible: navItem.badgeCount > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: -4
                        anchors.rightMargin: -6
                        width: Math.max(15, badgeTextBelow.implicitWidth + 5)
                        height: 15
                        radius: 7.5
                        color: Theme.primary

                        StyledText {
                            id: badgeTextBelow
                            anchors.centerIn: parent
                            text: navItem.badgeCount > 99 ? "99+" : String(navItem.badgeCount)
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: Theme.onPrimary
                        }
                    }
                }

                Item {
                    id: belowTextClip
                    Layout.fillWidth: true
                    implicitHeight: belowText.implicitHeight
                    clip: true
                    readonly property real overflow: Math.max(0, belowText.implicitWidth - width)
                    readonly property bool shouldScroll: overflow > 2 && root.visible && root.effectiveStyle === "below"

                    StyledText {
                        id: belowText
                        anchors.verticalCenter: parent.verticalCenter
                        x: belowTextClip.shouldScroll ? 0 : Math.max(0, (parent.width - implicitWidth) / 2)
                        text: navItem.itemText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Theme.fontWeightMedium
                        color: navItem.active ? (Theme.onSelectedContainer ?? Theme.primary) : Theme.surfaceText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        horizontalAlignment: Text.AlignLeft

                        SequentialAnimation on x {
                            running: belowTextClip.shouldScroll
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) belowText.x = Math.max(0, (belowTextClip.width - belowText.implicitWidth) / 2)
                            PauseAnimation { duration: 900 }
                            NumberAnimation {
                                from: 0
                                to: -belowTextClip.overflow
                                duration: Math.max(1200, Math.round(belowTextClip.overflow * 28))
                                easing.type: Easing.InOutQuad
                            }
                            PauseAnimation { duration: 900 }
                            NumberAnimation {
                                to: 0
                                duration: Math.max(800, Math.round(belowTextClip.overflow * 18))
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }
                }
            }

            // Next to Icons layout (default — matches SettingsSidebarItem)
            Item {
                anchors.fill: parent
                visible: root.effectiveStyle === "beside"

                Rectangle {
                    id: besideIconCircle
                    width: root.isCompact ? 30 : (SettingsMetrics.navIconSize ?? 36)
                    height: width
                    radius: Theme.fullRadius(width, height)
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    color: navItem.badgeColor

                    Behavior on color {
                        enabled: Theme.animationsEnabled
                        ColorAnimation {
                            duration: SettingsMetrics.fadeDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }

                    Image {
                        id: besideImg
                        anchors.centerIn: parent
                        width: root.isCompact ? Theme.iconSizeSmall + 4 : Theme.iconSizeMedium
                        height: width
                        source: navItem.resolvedIconUrl
                        sourceSize: Qt.size(width * 2, height * 2)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: false
                    }
                    MultiEffect {
                        anchors.fill: besideImg
                        source: besideImg
                        colorization: 1.0
                        colorizationColor: navItem.glyphColor
                        visible: navItem.itemIconUrl !== ""
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: navItem.itemIcon
                        size: root.isCompact ? Theme.iconSizeSmall + 2 : Theme.iconSizeMedium
                        color: navItem.glyphColor
                        filled: navItem.active
                        visible: navItem.itemIconUrl === ""
                    }
                }

                Rectangle {
                    id: besideBadge
                    visible: navItem.badgeCount > 0
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(20, badgeTextBeside.implicitWidth + 10)
                    height: 20
                    radius: 10
                    color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                    StyledText {
                        id: badgeTextBeside
                        anchors.centerIn: parent
                        text: navItem.badgeCount > 99 ? "99+" : String(navItem.badgeCount)
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Bold
                        color: Theme.primary
                    }
                }

                Column {
                    id: besideTextCol
                    anchors.left: besideIconCircle.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.right: besideBadge.visible ? besideBadge.left : parent.right
                    anchors.rightMargin: besideBadge.visible ? Theme.spacingS : Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingXXS

                    Item {
                        id: besideTitleClip
                        width: parent.width
                        implicitHeight: besideTitleText.implicitHeight
                        clip: true
                        readonly property real overflow: Math.max(0, besideTitleText.implicitWidth - width)
                        readonly property bool shouldScroll: overflow > 2 && root.visible && root.effectiveStyle === "beside"

                        StyledText {
                            id: besideTitleText
                            anchors.verticalCenter: parent.verticalCenter
                            x: 0
                            text: navItem.itemText
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Theme.fontWeightMedium
                            color: navItem.active ? (Theme.onSelectedContainer ?? Theme.primary) : Theme.surfaceText
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            horizontalAlignment: Text.AlignLeft

                            SequentialAnimation on x {
                                running: besideTitleClip.shouldScroll
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) besideTitleText.x = 0
                                PauseAnimation { duration: 900 }
                                NumberAnimation {
                                    to: -besideTitleClip.overflow
                                    duration: Math.max(1200, Math.round(besideTitleClip.overflow * 28))
                                    easing.type: Easing.InOutQuad
                                }
                                PauseAnimation { duration: 900 }
                                NumberAnimation {
                                    to: 0
                                    duration: Math.max(800, Math.round(besideTitleClip.overflow * 18))
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }
                    }

                    StyledText {
                        width: parent.width
                        text: navItem.itemHint
                        font.pixelSize: Theme.fontSizeSmall
                        color: navItem.active ? (Theme.onSelectedContainer ?? Theme.primary) : Theme.surfaceVariantText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        visible: navItem.itemHint !== "" && !root.isCompact
                        horizontalAlignment: Text.AlignLeft
                    }
                }
            }

            DTooltipHost {
                anchors.fill: parent
                enabled: root.effectiveStyle === "icons_only"
                text: navItem.itemText
            }

            MouseArea {
                id: itemMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => {
                    navItem.pointerFocused = true;
                    ripple.trigger(mouse.x, mouse.y);
                }
                onClicked: root.activated(navItem.index)
            }
        }
    }
}
