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

            // Group 3: Creative Tools (Crop & Annotate - Images only)
            RowLayout {
                visible: !ImageService.isVideoFile(ImageService.currentFilePath)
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
                    tooltipText: "Draw / Annotate (D / A)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.toggleDrawMode())
                }
            }

            // Group 4: Resize (Images only)
            RowLayout {
                visible: !ImageService.isVideoFile(ImageService.currentFilePath)
                Layout.alignment: Qt.AlignHCenter
                spacing: M3E.groupGap

                ConnectedEditBtn {
                    segIndex: 0
                    segCount: 1
                    editIconName: "photo_size_select_large"
                    label: "Resize"
                    tooltipText: "Resize Image (S)"
                    tooltipSide: "left"
                    onClicked: root.runEditAction(() => ImageService.toggleResizeMode())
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
        radius: Style.cornerRadiusXL
        color: Style.foregroundColor(Style.surfaceContainerHigh, false)
        border.color: Style.withAlpha(Style.primary, 0.22)
        border.width: 1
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

    // Crop controls — same pill & segmented look as GalleryDock
    RowLayout {
        id: cropRow
        anchors.centerIn: parent
        spacing: Style.spacingS
        readonly property real outerR: Style.buttonHeightXS / 2
        readonly property real innerR: Theme.cornerRadiusS ?? 8
        opacity: ImageService.cropMode ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on opacity {
            DAnim {
                duration: M3E.effectsMs
                easing.bezierCurve: M3E.curveEffects
            }
        }

        // 1. Cancel (First, error tinted)
        Rectangle {
            implicitWidth: cancelBtnRow.implicitWidth + Theme.spacingM * 2
            implicitHeight: Style.buttonHeightXS
            topLeftRadius: cropRow.outerR
            bottomLeftRadius: cropRow.outerR
            topRightRadius: (cancelCropMouse.containsMouse || cancelCropMouse.pressed) ? cropRow.outerR : cropRow.innerR
            bottomRightRadius: (cancelCropMouse.containsMouse || cancelCropMouse.pressed) ? cropRow.outerR : cropRow.innerR
            color: cancelCropMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.28) : Theme.withAlpha(Theme.error, 0.14)
            border.width: 1
            border.color: Theme.error

            Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Row {
                id: cancelBtnRow
                anchors.centerIn: parent
                spacing: 4
                DIcon { name: "close"; size: 16; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
            }

            MouseArea {
                id: cancelCropMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.cropOverlay) root.cropOverlay.cancelled()
            }

            DTooltipHost { target: parent; hoverArea: cancelCropMouse; text: "Cancel Crop (Esc)"; side: "top" }
        }

        // 2. Ratio DDropdown (Middle)
        DDropdown {
            id: ratioDropBtn
            compactMode: true
            openUpwards: true
            dropdownWidth: 110
            Layout.preferredHeight: Style.buttonHeightXS
            Layout.maximumHeight: Style.buttonHeightXS
            options: root.aspectModel.map(m => m.label)
            optionValues: root.aspectModel.map(m => m.ar === "" ? "free" : m.ar)
            currentValue: (root.cropOverlay && root.cropOverlay.aspectRatio !== "") ? root.cropOverlay.aspectRatio : "free"
            onValueChanged: value => {
                if (root.cropOverlay) {
                    root.cropOverlay.aspectRatio = (value === "free" ? "" : value);
                    root.cropOverlay._applyAspect();
                }
            }
        }

        // 3. Reset (Middle)
        Rectangle {
            implicitWidth: Style.buttonHeightXS
            implicitHeight: Style.buttonHeightXS
            radius: (resetCropMouse.containsMouse || resetCropMouse.pressed) ? cropRow.outerR : cropRow.innerR
            color: resetCropMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHighest
            border.width: 1
            border.color: resetCropMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

            Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            DIcon { anchors.centerIn: parent; name: "restart_alt"; size: 16; color: resetCropMouse.containsMouse ? Theme.primary : Theme.surfaceText }

            MouseArea {
                id: resetCropMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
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

            DTooltipHost { target: parent; hoverArea: resetCropMouse; text: "Reset Crop Selection"; side: "top" }
        }

        // 4. Done (Last)
        Rectangle {
            implicitWidth: doneBtnRow.implicitWidth + Theme.spacingM * 2
            implicitHeight: Style.buttonHeightXS
            topLeftRadius: (doneMouse.containsMouse || doneMouse.pressed) ? cropRow.outerR : cropRow.innerR
            bottomLeftRadius: (doneMouse.containsMouse || doneMouse.pressed) ? cropRow.outerR : cropRow.innerR
            topRightRadius: cropRow.outerR
            bottomRightRadius: cropRow.outerR
            color: doneMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.45) : Theme.withAlpha(Theme.primary, 0.28)
            border.width: 1
            border.color: Theme.primary

            Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Row {
                id: doneBtnRow
                anchors.centerIn: parent
                spacing: 4
                DIcon { name: "check"; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Done"; font.pixelSize: Theme.fontSizeSmall; font.weight: Theme.fontWeightMedium; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            }

            MouseArea {
                id: doneMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.cropOverlay) root.cropOverlay.applyCrop()
            }

            DTooltipHost { target: parent; hoverArea: doneMouse; text: "Apply Crop (Enter)"; side: "top" }
        }
    }
}
}

