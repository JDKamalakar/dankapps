import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    property var cropOverlay: null

    Timer {
        id: delayedEditTimer
        interval: Theme.mediumDuration + 120
        repeat: false
        property var pendingAction: null
        onTriggered: {
            if (pendingAction) {
                const fn = pendingAction;
                pendingAction = null;
                fn();
            }
        }
    }

    function runEditAction(fn) {
        if (Math.abs(ImageService.zoom - 1.0) > 0.01) {
            ImageService.resetZoom();
            delayedEditTimer.pendingAction = fn;
            delayedEditTimer.restart();
        } else {
            fn();
        }
    }

    readonly property var aspectModel: [
        { label: "Free", ar: "" },
        { label: "1:1",  ar: "1:1" },
        { label: "4:3",  ar: "4:3" },
        { label: "16:9", ar: "16:9" },
        { label: "3:2",  ar: "3:2" }
    ]
    readonly property int aspectIndex: {
        if (!cropOverlay) return 0
        const ar = cropOverlay.aspectRatio ?? ""
        for (let i = 0; i < aspectModel.length; i++) if (aspectModel[i].ar === ar) return i
        return 0
    }

    implicitWidth: ImageService.cropMode ? cropBar.implicitWidth : verticalSpeedDial.implicitWidth
    implicitHeight: ImageService.cropMode ? cropBar.implicitHeight : verticalSpeedDial.implicitHeight

    // ── 1. Editing Side Slider Panel ──────────
    Rectangle {
        id: verticalSpeedDial
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        implicitWidth: Math.max(260, editColumn.implicitWidth + Style.spacingL * 2)
        implicitHeight: editColumn.implicitHeight + bottomActionRow.implicitHeight + Style.spacingXL + Style.spacingL + (28 - Style.spacingM)
        radius: Style.cornerRadiusXL
        color: Style.withAlpha(Style.surfaceContainerHigh, 0.72)
        border.color: Qt.rgba(Style.outlineVariant.r, Style.outlineVariant.g, Style.outlineVariant.b, 0.30)
        border.width: Style.outlineWidth
        clip: true
        visible: opacity > 0
        opacity: ImageService.editMode && !ImageService.cropMode ? 1.0 : 0.0

        transform: Translate {
            x: (ImageService.editMode && !ImageService.cropMode) ? 0 : (verticalSpeedDial.width + 32)
            Behavior on x {
                DAnim {
                    duration: M3E.spatialFastMs
                    easing.bezierCurve: M3E.curveFastSpatial
                }
            }
        }

        Behavior on opacity {
            DAnim {
                duration: M3E.effectsMs
                easing.bezierCurve: M3E.curveEffects
            }
        }

        ElevationShadow {
            anchors.fill: parent
            z: -1
            targetRadius: parent.radius
            targetColor: parent.color
            level: Style.elevationLevel2
        }

        component ConnectedEditBtn: DActionButton {
            id: editBtnRoot
            property int segIndex: 0
            property int segCount: 2
            property bool segActive: false
            property string label: ""
            property string editIconName: ""
            property real iconRotation: 0
            readonly property real pillR: height / 2
            readonly property real leftR: M3E.leftRadius(segIndex, segCount, pillR, pressed, hovered, segActive, M3E.pressRadiusS)
            readonly property real rightR: M3E.rightRadius(segIndex, segCount, pillR, pressed, hovered, segActive, M3E.pressRadiusS)

            buttonSize: 44
            iconName: ""
            implicitWidth: label !== "" ? Math.max(112, btnContentRow.implicitWidth + Style.spacingM * 2) : buttonSize
            topLeftRadius: leftR
            bottomLeftRadius: leftR
            topRightRadius: rightR
            bottomRightRadius: rightR
            backgroundColor: segActive ? Theme.withAlpha(Theme.primary, 0.22) : (hovered ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72))
            border.width: 1
            border.color: (segActive || hovered) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
            iconColor: segActive ? Theme.primary : Theme.surfaceText
            scale: pressed ? 0.94 : (hovered ? 1.05 : 1.0)

            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

            onPressed: {
            }

            Row {
                id: btnContentRow
                anchors.centerIn: parent
                spacing: Style.spacingXS
                visible: editBtnRoot.label !== ""

                DIcon {
                    name: editBtnRoot.editIconName
                    size: Style.iconSizeSmall
                    color: editBtnRoot.iconColor
                    rotation: editBtnRoot.iconRotation
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: editBtnRoot.label
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: editBtnRoot.iconColor
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Behavior on topLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Behavior on bottomLeftRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Behavior on topRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
            Behavior on bottomRightRadius { DAnim { duration: M3E.spatialFastMs; easing.bezierCurve: M3E.curveFastSpatial } }
        }

        ColumnLayout {
            id: editColumn
            anchors.bottom: bottomActionRow.top
            anchors.bottomMargin: Style.spacingXL
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.spacingS

            // Group 1: Rotation Pair (Left & Right)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: M3E.groupGap

                ConnectedEditBtn {
                    segIndex: 0
                    segCount: 2
                    editIconName: "rotate_left"
                    label: "Rotate L"
                    tooltipText: "Rotate Counter-Clockwise (L / Shift+R)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.rotateCounterClockwise())
                }

                ConnectedEditBtn {
                    segIndex: 1
                    segCount: 2
                    editIconName: "rotate_right"
                    label: "Rotate R"
                    tooltipText: "Rotate Clockwise (R)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.rotateClockwise())
                }
            }

            // Group 2: Flip Pair (Horizontal & Vertical)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: M3E.groupGap

                ConnectedEditBtn {
                    segIndex: 0
                    segCount: 2
                    editIconName: "flip"
                    label: "Flip H"
                    tooltipText: "Flip Horizontally (H / M)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.toggleFlipHorizontal())
                }

                ConnectedEditBtn {
                    segIndex: 1
                    segCount: 2
                    editIconName: "flip"
                    label: "Flip V"
                    iconRotation: 90
                    tooltipText: "Flip Vertically (V)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.toggleFlipVertical())
                }
            }

            // Group 3: Creative Tools (Crop & Annotate)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: M3E.groupGap

                ConnectedEditBtn {
                    segIndex: 0
                    segCount: 2
                    segActive: ImageService.cropMode
                    editIconName: "crop"
                    label: "Crop"
                    tooltipText: "Crop Image (X)"
                    tooltipSide: "left"
                    stateColor: Style.primary
                    onClicked: root.runEditAction(() => ImageService.toggleCropMode())
                }

                ConnectedEditBtn {
                    segIndex: 1
                    segCount: 2
                    editIconName: "draw"
                    label: "Draw"
                    tooltipText: "Annotate in Quick Capture (A)"
                    tooltipSide: "left"
                    onClicked: ImageService.annotateImage()
                }
            }

            // Optional Group 4: Animation Play/Pause (if animated GIF/APNG)
            RowLayout {
                visible: ImageService.isAnimated
                Layout.alignment: Qt.AlignHCenter

                ConnectedEditBtn {
                    segIndex: 0
                    segCount: 1
                    segActive: !ImageService.isPlaying
                    editIconName: ImageService.isPlaying ? "pause" : "play_arrow"
                    label: ImageService.isPlaying ? "Pause" : "Play"
                    tooltipText: ImageService.isPlaying ? "Pause Animation (Space)" : "Play Animation (Space)"
                    tooltipSide: "left"
                    onClicked: ImageService.togglePlayback()
                }
            }
        }

        // Bottom-right Save (first) + Edit close (last) translucent segmented pill buttons
        RowLayout {
            id: bottomActionRow
            anchors.left: parent.left
            anchors.leftMargin: Style.spacingL
            anchors.right: parent.right
            anchors.rightMargin: 28 - Style.spacingM
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28 - Style.spacingM
            spacing: M3E.groupGap

            Rectangle {
                id: saveEditPill
                readonly property bool hasEdits: ImageService.normalizedRotation !== 0 || ImageService.flipH || ImageService.flipV
                Layout.fillWidth: true
                implicitHeight: Style.buttonHeightS
                topLeftRadius: height / 2
                bottomLeftRadius: height / 2
                topRightRadius: (hasEdits && (saveEditMouse.containsMouse || saveEditMouse.pressed)) ? height / 2 : 6
                bottomRightRadius: (hasEdits && (saveEditMouse.containsMouse || saveEditMouse.pressed)) ? height / 2 : 6
                color: (hasEdits && saveEditMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: (hasEdits && saveEditMouse.containsMouse) ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                opacity: hasEdits ? 1.0 : 0.45
                scale: (hasEdits && saveEditMouse.pressed) ? 0.96 : 1.0

                Behavior on topRightRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on bottomRightRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 150 } }

                Row {
                    id: saveEditRow
                    anchors.centerIn: parent
                    spacing: Style.spacingXS

                    DIcon {
                        name: "save"
                        size: 16
                        color: (saveEditPill.hasEdits && saveEditMouse.containsMouse) ? Theme.primary : Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: "Save"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        color: (saveEditPill.hasEdits && saveEditMouse.containsMouse) ? Theme.primary : Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: saveEditMouse
                    anchors.fill: parent
                    enabled: saveEditPill.hasEdits
                    hoverEnabled: true
                    cursorShape: saveEditPill.hasEdits ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: ImageService.toggleSaveMode()
                }
            }

            Rectangle {
                id: closeEditPill
                implicitWidth: closeEditRow.implicitWidth + Style.spacingM * 2
                implicitHeight: Style.buttonHeightS
                topLeftRadius: (closeEditMouse.containsMouse || closeEditMouse.pressed) ? height / 2 : 6
                bottomLeftRadius: (closeEditMouse.containsMouse || closeEditMouse.pressed) ? height / 2 : 6
                topRightRadius: height / 2
                bottomRightRadius: height / 2
                color: closeEditMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.withAlpha(Theme.surfaceContainerHighest, 0.72)
                border.width: 1
                border.color: closeEditMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)
                scale: closeEditMouse.pressed ? 0.96 : 1.0

                Behavior on topLeftRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 150 } }

                Row {
                    id: closeEditRow
                    anchors.centerIn: parent
                    spacing: Style.spacingS

                    Rectangle {
                        width: 22
                        height: 22
                        radius: width / 2
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter

                        DIcon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 14
                            color: Theme.onPrimary || Theme.primaryText
                        }
                    }

                    StyledText {
                        text: "Edit"
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        color: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: closeEditMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ImageService.editMode = false
                }
            }
        }
    }

    // ── 2. Horizontal Crop Bar (Only in crop mode at bottom center) ──────────────
    Rectangle {
        id: cropBar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        implicitHeight: Style.buttonHeightM
        implicitWidth: cropRow.implicitWidth + Style.spacingM * 2
        radius: Style.fullRadius(height, height)
        color: Style.withAlpha(Style.surfaceContainerHigh, 0.95)
        border.color: Qt.rgba(Style.outlineVariant.r, Style.outlineVariant.g, Style.outlineVariant.b, 0.30)
        border.width: Style.outlineWidth
        clip: true
        visible: opacity > 0
        opacity: ImageService.cropMode ? 1.0 : 0.0
        scale: ImageService.cropMode ? 1.0 : 0.88

        Behavior on opacity {
            DAnim {
                duration: M3E.effectsDefaultMs
                easing.bezierCurve: M3E.curveDefaultEffects
            }
        }
        Behavior on scale {
            DAnim {
                duration: M3E.spatialFastMs
                easing.bezierCurve: M3E.curveFastSpatial
            }
        }

        ElevationShadow {
            anchors.fill: parent
            z: -1
            targetRadius: parent.radius
            targetColor: parent.color
            level: Style.elevationLevel2
        }

        component BarSeparator: Rectangle {
            implicitWidth: Style.dividerWidth
            implicitHeight: Style.iconSizeMedium
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: Style.spacingXS / 2
            Layout.rightMargin: Style.spacingXS / 2
            color: Style.outlineVariant
            opacity: 0.35
        }

    // Crop controls — same pill background
    RowLayout {
        id: cropRow
        anchors.centerIn: parent
        spacing: Style.spacingXS
        opacity: ImageService.cropMode ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on opacity {
            DAnim {
                duration: M3E.effectsMs
                easing.bezierCurve: M3E.curveEffects
            }
        }

        // Ratio Dropdown (only enabled in Rectangle mode)
        DButton {
            id: ratioDropBtn
            enabled: !root.cropOverlay || root.cropOverlay.cropShape === "rect"
            opacity: enabled ? 1.0 : 0.45
            text: "Ratio: " + root.aspectModel[root.aspectIndex].label
            iconName: "aspect_ratio"
            buttonHeight: Style.buttonHeightXS
            backgroundColor: Style.surfaceContainerHighest
            textColor: Style.onSurfaceVariant
            tooltipText: "Aspect Ratio"
            tooltipSide: "top"
            onClicked: ratioMenu.open()

            Menu {
                id: ratioMenu
                y: -implicitHeight - 8
                Repeater {
                    model: root.aspectModel
                    MenuItem {
                        text: modelData.label
                        onTriggered: {
                            if (root.cropOverlay) {
                                root.cropOverlay.aspectRatio = modelData.ar;
                                root.cropOverlay._applyAspect();
                            }
                        }
                    }
                }
            }
        }

        // Shape Dropdown
        DButton {
            id: shapeDropBtn
            readonly property var shapeLabels: ({ "rect": "Rectangle", "circle": "Circle / Oval", "star": "Star" })
            text: "Shape: " + (shapeLabels[root.cropOverlay ? root.cropOverlay.cropShape : "rect"] || "Rectangle")
            iconName: "category"
            buttonHeight: Style.buttonHeightXS
            backgroundColor: Style.surfaceContainerHighest
            textColor: Style.onSurfaceVariant
            tooltipText: "Crop Shape"
            tooltipSide: "top"
            onClicked: shapeMenu.open()

            Menu {
                id: shapeMenu
                y: -implicitHeight - 8
                MenuItem {
                    text: "Rectangle"
                    onTriggered: if (root.cropOverlay) root.cropOverlay.cropShape = "rect"
                }
                MenuItem {
                    text: "Circle / Oval"
                    onTriggered: if (root.cropOverlay) root.cropOverlay.cropShape = "circle"
                }
                MenuItem {
                    text: "Star"
                    onTriggered: if (root.cropOverlay) root.cropOverlay.cropShape = "star"
                }
            }
        }

        // Rounded corners control (enabled when not using ratio)
        RowLayout {
            visible: root.cropOverlay && root.cropOverlay.aspectRatio === ""
            spacing: 4

            DActionButton {
                iconName: "remove"
                iconSize: Style.iconSizeSmall
                buttonSize: Style.buttonHeightXS
                tooltipText: "Decrease Corner Radius"
                tooltipSide: "top"
                onClicked: if (root.cropOverlay) root.cropOverlay.shapeRadius = Math.max(0, root.cropOverlay.shapeRadius - 4)
            }

            StyledText {
                text: (root.cropOverlay ? Math.round(root.cropOverlay.shapeRadius) : 0) + "px"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }

            DActionButton {
                iconName: "add"
                iconSize: Style.iconSizeSmall
                buttonSize: Style.buttonHeightXS
                tooltipText: "Increase Corner Radius"
                tooltipSide: "top"
                onClicked: if (root.cropOverlay) root.cropOverlay.shapeRadius = Math.min(64, root.cropOverlay.shapeRadius + 4)
            }
        }

        BarSeparator {}

        DActionButton {
            iconName: "restart_alt"
            iconSize: Style.iconSizeMedium
            buttonSize: Style.buttonHeightXS
            tooltipText: "Reset Crop Selection"
            tooltipSide: "top"
            onClicked: {
                if (root.cropOverlay) {
                    root.cropOverlay.aspectRatio = ""
                    root.cropOverlay.cropX = root.cropOverlay.imageX
                    root.cropOverlay.cropY = root.cropOverlay.imageY
                    root.cropOverlay.cropW = root.cropOverlay.imageW
                    root.cropOverlay.cropH = root.cropOverlay.imageH
                }
            }
        }

        BarSeparator {}

        DButton {
            text: "Cancel"
            iconName: "close"
            buttonHeight: Style.buttonHeightXS
            backgroundColor: Style.surfaceContainerHighest
            textColor: Style.onSurfaceVariant
            tooltipText: "Cancel Crop (Esc)"
            tooltipSide: "top"
            onClicked: {
                if (root.cropOverlay)
                    root.cropOverlay.cancelled()
            }
        }

        DButton {
            text: "Done"
            iconName: "check"
            buttonHeight: Style.buttonHeightXS
            backgroundColor: Style.primary
            textColor: Style.onPrimary
            tooltipText: "Apply Crop (Enter)"
            tooltipSide: "top"
            onClicked: {
                if (root.cropOverlay)
                    root.cropOverlay.applyCrop()
            }
        }
    }
}
}

