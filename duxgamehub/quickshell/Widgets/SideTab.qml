import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services

// One of the tabs next to a SidePanes.
StyledButton {
    id: root

    property string label: ""
    property string detail: ""
    property string iconName: ""
    // Shown instead of the icon.
    property string image: ""
    property bool cropImage: false
    property bool current: false
    property bool accented: false
    property bool failed: false
    property bool segmented: false
    property int segmentIndex: 0
    property int segmentCount: 1
    property bool vertical: true
    property string hintButton: ""
    property string hintKey: ""
    readonly property bool isFirst: segmentIndex === 0
    readonly property bool isLast: segmentIndex >= segmentCount - 1
    readonly property bool isSingle: segmentCount <= 1
    readonly property real outerR: Theme.cornerRadiusL
    readonly property real innerR: 5
    readonly property real targetR: (current || hovered || visualFocus) ? outerR : innerR
    readonly property color contentColor: current ? Theme.onSecondaryContainer : Theme.surfaceText
    readonly property bool pictured: image !== "" && picture.status !== Image.Error

    implicitHeight: detail ? 64 : (segmented ? 54 : 44)
    radius: segmented ? innerR : Theme.cornerRadiusL
    topLeftRadius: !segmented ? Theme.cornerRadiusL : (isSingle || isFirst) ? outerR : targetR
    topRightRadius: !segmented ? Theme.cornerRadiusL : (isSingle || (vertical ? isFirst : isLast)) ? outerR : targetR
    bottomLeftRadius: !segmented ? Theme.cornerRadiusL : (isSingle || (vertical ? isLast : isFirst)) ? outerR : targetR
    bottomRightRadius: !segmented ? Theme.cornerRadiusL : (isSingle || isLast) ? outerR : targetR
    color: current ? Theme.secondaryContainer : (segmented ? (hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow) : "transparent")
    border.width: segmented ? 1 : 0
    border.color: segmented ? (current ? Theme.withAlpha(Theme.primary, 0.55) : Theme.withAlpha(Theme.outlineVariant, 0.7)) : "transparent"
    Accessible.role: Accessible.PageTab
    Accessible.name: detail ? label + ", " + detail : label

    Behavior on topLeftRadius {
        enabled: root.segmented && Theme.animationsEnabled
        NumberAnimation { duration: Theme.expressiveDurations.expressiveFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial }
    }
    Behavior on topRightRadius {
        enabled: root.segmented && Theme.animationsEnabled
        NumberAnimation { duration: Theme.expressiveDurations.expressiveFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial }
    }
    Behavior on bottomLeftRadius {
        enabled: root.segmented && Theme.animationsEnabled
        NumberAnimation { duration: Theme.expressiveDurations.expressiveFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial }
    }
    Behavior on bottomRightRadius {
        enabled: root.segmented && Theme.animationsEnabled
        NumberAnimation { duration: Theme.expressiveDurations.expressiveFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial }
    }

    FocusRing {
        visible: !root.segmented && root.visualFocus
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Theme.focusRingOffset
        topLeftRadius: root.topLeftRadius + Theme.focusRingOffset
        topRightRadius: root.topRightRadius + Theme.focusRingOffset
        bottomLeftRadius: root.bottomLeftRadius + Theme.focusRingOffset
        bottomRightRadius: root.bottomRightRadius + Theme.focusRingOffset
        color: "transparent"
        border.width: Theme.focusRingWidth
        border.color: Theme.focusRingColor
        visible: root.segmented && root.visualFocus
    }

    StateLayer {
        control: root
        stateColor: root.contentColor
    }

    ClippingRectangle {
        id: badge

        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        width: root.detail ? Theme.buttonHeightS : Theme.buttonHeightXS
        height: width
        radius: Theme.cornerRadiusM
        color: root.failed ? Theme.errorContainer : root.pictured ? "transparent" : root.current ? Theme.withAlpha(root.contentColor, 0.12) : Theme.surfaceContainerHighest

        Image {
            id: picture

            anchors.fill: parent
            visible: root.pictured
            source: root.image
            sourceSize: Qt.size(160, 160)
            fillMode: root.cropImage ? Image.PreserveAspectCrop : Image.PreserveAspectFit
            asynchronous: true
            mipmap: true
        }

        DIcon {
            anchors.centerIn: parent
            visible: !root.pictured
            name: root.iconName
            size: root.detail ? Theme.iconSizeMedium : Theme.iconSizeSmall
            color: root.failed ? Theme.onErrorContainer : root.contentColor
        }
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: tabHintWrap.visible ? tabHintWrap.left : parent.right
        anchors.rightMargin: tabHintWrap.visible ? Theme.spacingS : Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            text: root.label
            color: root.contentColor
            font.weight: Theme.fontWeightMedium
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.detail
            color: root.failed ? Theme.error : root.accented && !root.current ? Theme.primary : root.contentColor
            opacity: root.accented || root.failed ? 1 : 0.7
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
    }

    Item {
        id: tabHintWrap
        readonly property bool showPad: Gamepad.hinting && root.hintButton !== ""
        readonly property bool showKey: !Gamepad.hinting && root.hintKey !== ""
        visible: showPad || showKey
        width: showPad ? 22 : (showKey ? tabKeyHintTxt.implicitWidth + 12 : 0)
        height: 22
        z: 2
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter

        PadButton {
            id: tabPadHint
            visible: tabHintWrap.showPad
            anchors.centerIn: parent
            button: root.hintButton
            size: 22
            tint: root.current ? root.contentColor : Theme.surfaceText
        }

        Rectangle {
            id: tabKeyHint
            visible: tabHintWrap.showKey
            anchors.fill: parent
            radius: 6
            color: root.current ? Theme.withAlpha(root.contentColor, 0.2) : Theme.withAlpha(Theme.surfaceText, 0.12)
            StyledText {
                id: tabKeyHintTxt
                anchors.centerIn: parent
                text: root.hintKey
                font.pixelSize: 11
                font.weight: Font.Bold
                color: root.current ? root.contentColor : Theme.surfaceVariantText
            }
        }
    }
}
