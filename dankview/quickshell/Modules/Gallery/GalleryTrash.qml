import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    readonly property string query: ImageService.searchQueryDebounced
    readonly property var allTrash: ImageService.trashImages || []

    readonly property var filteredTrash: {
        const q = (root.query || "").toLowerCase();
        const mediaType = ImageService.filterMediaType || "All";
        const dateFilter = ImageService.filterDateAdded || "All";
        const incHidden = ImageService.filterIncludeHidden;
        const sortOrder = ImageService.filterSortOrder || "Newest first";
        const nowSec = Date.now() / 1000;

        let list = allTrash.filter(item => {
            if (q) {
                const name = (item.name || "").toLowerCase();
                const orig = (item.originalPath || "").toLowerCase();
                if (name.indexOf(q) === -1 && orig.indexOf(q) === -1) return false;
            }
            if (!incHidden && (item.name || "").startsWith(".")) return false;
            const p = item.path || "";
            const isVid = !!(item.isVideo || /\.(mp4|mkv|webm|mov|avi|m4v|flv|wmv)$/i.test(p));
            if (mediaType === "Images" || mediaType === "Images only") {
                if (/\.gif$/i.test(p) || isVid) return false;
            } else if (mediaType === "Videos") {
                if (!isVid) return false;
            } else if (mediaType === "GIFs" || mediaType === "GIFs / Animations") {
                if (!/\.gif$/i.test(p)) return false;
            }
            if (dateFilter !== "All" && dateFilter !== "Any time" && item.modTime > 0) {
                const age = nowSec - item.modTime;
                if (dateFilter === "Today" && age > 86400) return false;
                if ((dateFilter === "7 days" || dateFilter === "Last 7 days") && age > 7 * 86400) return false;
                if ((dateFilter === "30 days" || dateFilter === "Last 30 days") && age > 30 * 86400) return false;
                if ((dateFilter === "1 year" || dateFilter === "This year") && age > 365 * 86400) return false;
            }
            return true;
        });

        if (sortOrder === "Oldest first") {
            list = list.slice().reverse();
        } else if (sortOrder === "Name (A-Z)" || sortOrder === "Name (A–Z)") {
            list = list.slice().sort((a, b) => (a.name || "").localeCompare(b.name || "", undefined, { numeric: true, sensitivity: "base" }));
        } else if (sortOrder === "Name (Z-A)" || sortOrder === "Name (Z–A)") {
            list = list.slice().sort((a, b) => (b.name || "").localeCompare(a.name || "", undefined, { numeric: true, sensitivity: "base" }));
        }
        return list;
    }

    readonly property var targetTileSizes: [100, 135, 170, 230, 320]
    readonly property int zoomIdx: Math.max(0, Math.min(4, (ImageService.galleryZoomLevel || 3) - 1))
    readonly property int targetTileSize: SettingsData.galleryItemSize > 0 ? Math.round(SettingsData.galleryItemSize * (targetTileSizes[zoomIdx] / 170)) : targetTileSizes[zoomIdx]
    readonly property int columns: Math.max(1, Math.floor((width - 40) / targetTileSize))
    readonly property real tileWidth: Math.floor((width - 40 - (columns - 1) * 10) / columns)

    WheelHandler {
        target: null
        acceptedModifiers: Qt.ControlModifier
        onWheel: (event) => {
            if (event.angleDelta.y > 0) {
                ImageService.galleryZoomLevel = Math.min(5, (ImageService.galleryZoomLevel || 3) + 1);
            } else if (event.angleDelta.y < 0) {
                ImageService.galleryZoomLevel = Math.max(1, (ImageService.galleryZoomLevel || 3) - 1);
            }
            event.accepted = true;
        }
    }

    Connections {
        target: ImageService
        function onScrollToTopRequested() {
            flick.stopMomentum();
            flick.contentY = 0;
            flick.prevContentY = 0;
            flick.accumulatedDown = 0;
            ImageService.searchBarCollapsed = false;
        }
        function onSearchBarCollapsedChanged() {
            if (!ImageService.searchBarCollapsed) {
                flick.prevContentY = flick.contentY;
                flick.accumulatedDown = 0;
            }
        }
    }

    // Scrollable content
    DFlickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 40
        clip: true

        property real prevContentY: 0
        property real accumulatedDown: 0

        onContentYChanged: {
            if (contentY <= 8) {
                accumulatedDown = 0;
                ImageService.searchBarCollapsed = false;
            } else {
                const delta = contentY - prevContentY;
                if (delta > 0) {
                    accumulatedDown += delta;
                    if (accumulatedDown > 12 && contentY > 20) {
                        if (!ImageService.searchQuery) {
                            ImageService.searchBarCollapsed = true;
                        }
                    }
                } else if (delta < -2) {
                    accumulatedDown = 0;
                }
            }
            prevContentY = contentY;
        }

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: 20

            // Spacer for floating search bar
            Item {
                Layout.fillWidth: true
                implicitHeight: 64
            }

            // Top Header: Title, Count & Action Buttons
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Style.spacingS
                Layout.rightMargin: Style.spacingS
                spacing: Style.spacingM

                ColumnLayout {
                    spacing: 2
                    RowLayout {
                        spacing: 6
                        DIcon {
                            name: "delete"
                            size: Theme.iconSizeMedium
                            color: Theme.error
                        }
                        StyledText {
                            text: "Trash"
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Theme.fontWeightBold
                            color: Theme.surfaceText
                        }
                    }
                    StyledText {
                        Layout.leftMargin: Theme.iconSizeMedium + 6
                        text: root.allTrash.length > 0
                            ? (root.allTrash.length + (root.allTrash.length === 1 ? " image in trash" : " images in trash"))
                            : "Trash is empty"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: root.allTrash.length > 0
                    implicitWidth: emptyTrashRow.implicitWidth + Theme.spacingM * 2
                    implicitHeight: Style.buttonHeightXS
                    radius: (emptyTrashMouse.containsMouse || emptyTrashMouse.pressed) ? height / 2 : (Theme.cornerRadiusS ?? 8)
                    color: emptyTrashMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.25) : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: emptyTrashMouse.containsMouse ? Theme.error : (Theme.outlineMedium ?? Theme.outlineVariant)

                    Behavior on radius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on color { DColorAnim { duration: Theme.shortDuration } }

                    Row {
                        id: emptyTrashRow
                        anchors.centerIn: parent
                        spacing: 4
                        DIcon { name: "delete_forever"; size: 14; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                        StyledText {
                            text: "Empty Trash"
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.error
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: emptyTrashMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: emptyTrashConfirmPopup.open()
                    }
                }
            }

            // Grid of Trashed Images (Reusing GalleryThumbnail with isTrashMode)
            Grid {
                Layout.fillWidth: true
                Layout.leftMargin: Style.spacingS
                Layout.rightMargin: Style.spacingS
                Layout.preferredHeight: visible ? implicitHeight : 0
                visible: root.filteredTrash.length > 0 && SettingsData.galleryThumbnailLayout !== "masonry"
                columns: root.columns
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: SettingsData.galleryThumbnailLayout === "masonry" ? [] : root.filteredTrash

                    delegate: GalleryThumbnail {
                        imageItem: modelData
                        tileSize: root.tileWidth
                        isTrashMode: true
                    }
                }
            }

            MasonryGrid {
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? implicitHeight : 0
                visible: root.filteredTrash.length > 0 && SettingsData.galleryThumbnailLayout === "masonry"
                model: SettingsData.galleryThumbnailLayout === "masonry" ? root.filteredTrash : []
                columns: root.columns
                tileWidth: root.tileWidth
                spacing: 10
                isTrashMode: true
            }
        }
    }

    // Empty State
    Item {
        anchors.fill: parent
        visible: root.filteredTrash.length === 0 && !ImageService.isTrashLoading

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            DIcon {
                Layout.alignment: Qt.AlignHCenter
                name: root.query !== "" ? "search_off" : "delete_outline"
                size: 48
                color: Theme.surfaceVariantText
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: root.query !== "" ? ('No results for "' + ImageService.searchQuery + '"') : "Trash is empty"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightBold
                color: Theme.surfaceText
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: root.query !== "" ? "Try a different search term" : "Images moved to trash will appear here"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }

    // Loading State
    Item {
        anchors.fill: parent
        visible: ImageService.isTrashLoading && root.allTrash.length === 0

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            DIcon {
                Layout.alignment: Qt.AlignHCenter
                name: "refresh"
                size: 40
                color: Theme.primary
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: "Loading trash..."
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
            }
        }
    }

    DDialog {
        id: confirmDialog
        anchors.fill: parent
        z: 200
        embedded: false
        opened: false
        title: "Empty Trash?"
        supportingText: "All items in the trash will be permanently deleted. This action cannot be undone."
        maximumWidth: 420

        onAccepted: {
            opened = false;
            ImageService.emptyTrash();
        }
        onRejected: {
            opened = false;
        }

        actions: [
            DButton {
                text: "Cancel"
                backgroundColor: "transparent"
                textColor: Style.onSurface
                onClicked: confirmDialog.rejected()
            },
            DButton {
                text: "Empty"
                backgroundColor: Style.errorContainer
                textColor: Style.onErrorContainer
                onClicked: confirmDialog.accepted()
            }
        ]
    }

    Popup {
        id: emptyTrashConfirmPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: Theme.spacingXL
        width: 720
        background: Rectangle {
            radius: Theme.cornerRadiusXL
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineMedium ?? Theme.outlineVariant
        }

        contentItem: ColumnLayout {
            spacing: Theme.spacingM

            RowLayout {
                spacing: Theme.spacingS
                DIcon { name: "delete_forever"; size: Theme.iconSizeMedium; color: Theme.error }
                StyledText {
                    text: "Empty trash?"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightBold
                    color: Theme.surfaceText
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "All items in trash will be permanently deleted and cannot be recovered."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 680
                Layout.preferredHeight: 380
                Layout.maximumWidth: 680
                Layout.maximumHeight: 380

                AnimatedImage {
                    id: trashDelAnim
                    anchors.fill: parent
                    source: emptyTrashConfirmPopup.visible ? "file:///home/JD/Downloads/Projects/dankapps/dankview/assets/Animation/Delete_Permanantly.webp" : ""
                    playing: emptyTrashConfirmPopup.visible
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                Rectangle {
                    id: trashDelMask
                    anchors.fill: parent
                    radius: Theme.cornerRadiusL
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: trashDelAnim
                    maskEnabled: true
                    maskSource: trashDelMask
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
                    topRightRadius: (cancelEmptyMouse.containsMouse || cancelEmptyMouse.pressed) ? parent.outerR : parent.innerR
                    bottomRightRadius: (cancelEmptyMouse.containsMouse || cancelEmptyMouse.pressed) ? parent.outerR : parent.innerR
                    color: cancelEmptyMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: Theme.outlineMedium ?? Theme.outlineVariant

                    Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 4
                        DIcon { name: "close"; size: 15; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Cancel"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: cancelEmptyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: emptyTrashConfirmPopup.close()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Style.buttonHeightS
                    topLeftRadius: (confirmEmptyMouse.containsMouse || confirmEmptyMouse.pressed) ? parent.outerR : parent.innerR
                    bottomLeftRadius: (confirmEmptyMouse.containsMouse || confirmEmptyMouse.pressed) ? parent.outerR : parent.innerR
                    topRightRadius: parent.outerR
                    bottomRightRadius: parent.outerR
                    color: confirmEmptyMouse.containsMouse ? Theme.withAlpha(Theme.error, 0.45) : Theme.withAlpha(Theme.error, 0.28)
                    border.width: 1
                    border.color: Theme.error

                    Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 4
                        DIcon { name: "delete_forever"; size: 15; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "Empty Trash"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.error; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: confirmEmptyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            emptyTrashConfirmPopup.close();
                            ImageService.scheduleUndoable("Trash emptied", () => ImageService.emptyTrash());
                        }
                    }
                }
            }
        }
    }
}
