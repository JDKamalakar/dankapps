import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    readonly property var rawGroups: (ImageService.galleryData && ImageService.galleryData.groups) ? ImageService.galleryData.groups : []
    readonly property string query: ImageService.searchQueryDebounced

    function matchesQuery(img) {
        if (!query) return true
        const ln = img._lowerName || (img.name || "").toLowerCase()
        const lp = img._lowerPath || (img.path || "").toLowerCase()
        return ln.indexOf(query) !== -1 || lp.indexOf(query) !== -1
    }

    function matchesFilters(img) {
        const isVid = !!(img.isVideo || /\.(mp4|mkv|webm|mov|avi|m4v|flv|wmv)$/i.test(img.path));
        if (ImageService.filterMediaType === "Images only" || ImageService.filterMediaType === "Images") {
            if (/\.gif$/i.test(img.path) || isVid) return false
        } else if (ImageService.filterMediaType === "Videos") {
            if (!isVid) return false
        } else if (ImageService.filterMediaType === "GIFs / Animations" || ImageService.filterMediaType === "GIFs") {
            if (!/\.gif$/i.test(img.path)) return false
        }

        if (!ImageService.filterIncludeHidden && (img.name || "").startsWith(".")) {
            return false
        }

        if (ImageService.filterDateAdded !== "Any time" && ImageService.filterDateAdded !== "All" && img.modTime > 0) {
            const nowSec = Date.now() / 1000
            const diffSec = nowSec - img.modTime
            if (ImageService.filterDateAdded === "Today" && diffSec > 86400) return false
            if ((ImageService.filterDateAdded === "7 days" || ImageService.filterDateAdded === "Last 7 days") && diffSec > 7 * 86400) return false
            if ((ImageService.filterDateAdded === "30 days" || ImageService.filterDateAdded === "Last 30 days") && diffSec > 30 * 86400) return false
            if ((ImageService.filterDateAdded === "1 year" || ImageService.filterDateAdded === "This year") && diffSec > 365 * 86400) return false
        }

        return true
    }

    readonly property var filteredGroups: {
        let base = rawGroups
        const cat = ImageService.selectedCategory
        let result = []
        const seenInTimeline = new Set()

        for (let i = 0; i < base.length; i++) {
            const grp = base[i]
            const imgs = grp.images.filter(img => {
                if (!img || !img.path) return false
                if (ImageService.isPathRemoved(img.path, img.category)) return false
                if (cat && cat !== "All") {
                    if (cat === "Favorites") {
                        if (!ImageService.isFavorite(img.path)) return false
                    } else if (img.category !== cat) {
                        return false
                    }
                }
                if (!matchesQuery(img) || !matchesFilters(img)) return false
                if (seenInTimeline.has(img.path)) return false
                seenInTimeline.add(img.path)
                return true
            })
            if (imgs.length > 0) result.push({ dateGroup: grp.dateGroup, images: imgs })
        }

        const grouping = root.timelineGrouping || "day";
        if (grouping !== "day" && (ImageService.selectedCategory === "All" || !ImageService.selectedCategory)) {
            const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
            const shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
            const grouped = {};
            const order = [];
            for (let i = 0; i < result.length; i++) {
                const imgs = result[i].images;
                for (let j = 0; j < imgs.length; j++) {
                    const img = imgs[j];
                    const ts = img.modTime || 0;
                    const d = new Date(ts > 1e12 ? ts : ts * 1000);
                    let key = result[i].dateGroup;
                    if (grouping === "year") {
                        key = d.getFullYear().toString();
                    } else if (grouping === "month") {
                        key = months[d.getMonth()] + " " + d.getFullYear();
                    } else if (grouping === "week") {
                        const day = d.getDay();
                        const diff = d.getDate() - day + (day === 0 ? -6 : 1);
                        const weekStart = new Date(d.getFullYear(), d.getMonth(), diff);
                        key = "Week of " + shortMonths[weekStart.getMonth()] + " " + weekStart.getDate() + ", " + weekStart.getFullYear();
                    }
                    if (!grouped[key]) {
                        grouped[key] = [];
                        order.push(key);
                    }
                    grouped[key].push(img);
                }
            }
            const regrouped = [];
            for (let k = 0; k < order.length; k++) {
                regrouped.push({ dateGroup: order[k], images: grouped[order[k]] });
            }
            result = regrouped;
        }

        const sortOrder = ImageService.filterSortOrder
        if (sortOrder === "Oldest first") {
            const rev = []
            for (let i = result.length - 1; i >= 0; i--) {
                const g = result[i]
                rev.push({ dateGroup: g.dateGroup, images: g.images.slice().reverse() })
            }
            return rev
        } else if (sortOrder === "Name (A-Z)") {
            const sorted = []
            for (let i = 0; i < result.length; i++) {
                const g = result[i]
                sorted.push({ dateGroup: g.dateGroup, images: g.images.slice().sort((a, b) => (a.name || "").localeCompare(b.name || "", undefined, { numeric: true, sensitivity: 'base' })) })
            }
            return sorted
        } else if (sortOrder === "Name (Z-A)") {
            const sorted = []
            for (let i = 0; i < result.length; i++) {
                const g = result[i]
                sorted.push({ dateGroup: g.dateGroup, images: g.images.slice().sort((a, b) => (b.name || "").localeCompare(a.name || "", undefined, { numeric: true, sensitivity: 'base' })) })
            }
            return sorted
        }

        return result
    }
    onFilteredGroupsChanged: ImageService.clearSelectionRangePreview()

    readonly property var navigationPaths: {
        const paths = []
        for (let i = 0; i < filteredGroups.length; i++) {
            const images = filteredGroups[i].images
            for (let j = 0; j < images.length; j++) {
                if (images[j] && images[j].path)
                    paths.push(images[j].path)
            }
        }
        return paths
    }

    readonly property var targetTileSizes: [100, 135, 170, 230, 320]
    readonly property int zoomIdx: Math.max(0, Math.min(4, (ImageService.galleryZoomLevel || 3) - 1))
    readonly property int targetTileSize: SettingsData.galleryItemSize > 0 ? Math.round(SettingsData.galleryItemSize * (targetTileSizes[zoomIdx] / 170)) : targetTileSizes[zoomIdx]
    readonly property real gridSpacing: Theme.spacingM
    readonly property real availGridWidth: Math.max(100, width - Theme.spacingM * 4)
    readonly property int columns: Math.max(1, Math.floor((availGridWidth + gridSpacing) / (targetTileSize + gridSpacing)))
    readonly property real tileWidth: Math.max(40, Math.floor((availGridWidth - (columns - 1) * gridSpacing) / columns))

    WheelHandler {
        target: null
        acceptedModifiers: Qt.ControlModifier
        onWheel: (event) => {
            if (event.angleDelta.y > 0) {
                ImageService.galleryZoomLevel = Math.min(5, (ImageService.galleryZoomLevel || 3) + 1)
            } else if (event.angleDelta.y < 0) {
                ImageService.galleryZoomLevel = Math.max(1, (ImageService.galleryZoomLevel || 3) - 1)
            }
            event.accepted = true
        }
    }

    property real lastContentY: -72
    property string lastCategory: ImageService.selectedCategory
    readonly property string timelineGrouping: SettingsData.galleryTimelineGrouping

    function resetScroll() {
        const topY = list.originY < 0 ? list.originY : -72
        root.lastContentY = topY
        list.savedY = topY
        list.prevContentY = topY
        list.accumulatedDown = 0
        list.contentY = topY
        list.stopMomentum()
        ImageService.searchBarCollapsed = false
    }

    readonly property bool showRecents: {
        return Boolean(ImageService.recentImages && ImageService.recentImages.length > 0) &&
               !root.query &&
               (ImageService.selectedCategory === "All" || !ImageService.selectedCategory) &&
               !ImageService.hasActiveFilters
    }

    onVisibleChanged: {
        if (visible) {
            const topY = list.originY < 0 ? list.originY : -72
            if (root.lastContentY > topY) {
                Qt.callLater(() => {
                    if (root.visible && root.lastContentY > (list.originY < 0 ? list.originY : -72)) {
                        list.contentY = root.lastContentY
                        list.savedY = root.lastContentY
                        list.prevContentY = root.lastContentY
                    }
                })
            }
        }
    }

    Connections {
        target: ImageService
        function onScrollToTopRequested() {
            root.resetScroll()
        }
        function onSelectedCategoryChanged() {
            root.resetScroll()
        }
        function onGalleryTabChanged() {
            if (ImageService.galleryTab === "gallery" || ImageService.galleryTab === "timeline") {
                const topY = list.originY < 0 ? list.originY : -72
                if (root.lastContentY > topY) {
                    list.contentY = root.lastContentY
                    list.savedY = root.lastContentY
                    list.prevContentY = root.lastContentY
                }
            }
        }
        function onSearchQueryDebouncedChanged() {
            root.resetScroll()
        }
        function onSearchBarCollapsedChanged() {
            if (!ImageService.searchBarCollapsed) {
                list.prevContentY = list.contentY
                list.accumulatedDown = 0
            }
        }
    }

    // Virtualized list of date groups — DListView provides DMS momentum and accelerated wheel/touchpad scrolling
    DListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: Theme.spacingM
        anchors.rightMargin: Theme.spacingM
        clip: true
        maximumFlickVelocity: 4500
        flickDeceleration: 2200
        model: root.filteredGroups
        spacing: 24
        cacheBuffer: 400
        topMargin: 0
        reuseItems: true
        fadeEdges: false
        showScrollBar: true

        header: ColumnLayout {
            width: list.width
            spacing: 0

            Item {
                Layout.fillWidth: true
                implicitHeight: 72
            }

            ColumnLayout {
                id: recentsContainer
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                visible: root.showRecents
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    DIcon {
                        name: "history"
                        size: Theme.iconSizeMedium
                        color: Theme.primary
                    }

                    StyledText {
                        text: "Recent"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                    }

                    Item { Layout.fillWidth: true }

                    // Segmented group for scroll + Clear buttons
                    RowLayout {
                        spacing: 4
                        readonly property real outerR: Style.buttonHeightXS / 2
                        readonly property real innerR: Theme.cornerRadiusS ?? 8

                        Rectangle {
                            readonly property bool canPrev: recentCarousel.contentWidth > recentCarousel.width && (recentCarousel.stepAnimRunning ? recentCarousel.targetContentX : recentCarousel.contentX) > recentCarousel.originX + 1
                            implicitWidth: Style.buttonHeightXS
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: parent.outerR
                            bottomLeftRadius: parent.outerR
                            topRightRadius: (prevMouse.containsMouse || prevMouse.pressed) ? parent.outerR : parent.innerR
                            bottomRightRadius: (prevMouse.containsMouse || prevMouse.pressed) ? parent.outerR : parent.innerR
                            color: prevMouse.containsMouse && canPrev ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: Theme.outlineMedium ?? Theme.outlineVariant
                            opacity: canPrev ? 1.0 : 0.4

                            Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on color { DColorAnim { duration: Theme.shortDuration } }

                            DIcon { anchors.centerIn: parent; name: "chevron_left"; size: 16; color: Theme.surfaceText }
                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                enabled: parent.canPrev
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: recentCarousel.scrollBatch(-1)
                            }
                        }

                        Rectangle {
                            readonly property bool canNext: recentCarousel.contentWidth > recentCarousel.width && (recentCarousel.stepAnimRunning ? recentCarousel.targetContentX : recentCarousel.contentX) < (recentCarousel.originX + recentCarousel.contentWidth - recentCarousel.width - 1)
                            implicitWidth: Style.buttonHeightXS
                            implicitHeight: Style.buttonHeightXS
                            radius: (nextMouse.containsMouse || nextMouse.pressed) ? parent.outerR : parent.innerR
                            color: nextMouse.containsMouse && canNext ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: Theme.outlineMedium ?? Theme.outlineVariant
                            opacity: canNext ? 1.0 : 0.4

                            Behavior on radius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on color { DColorAnim { duration: Theme.shortDuration } }

                            DIcon { anchors.centerIn: parent; name: "chevron_right"; size: 16; color: Theme.surfaceText }
                            MouseArea {
                                id: nextMouse
                                anchors.fill: parent
                                enabled: parent.canNext
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: recentCarousel.scrollBatch(1)
                            }
                        }

                        Rectangle {
                            implicitWidth: clearRecentRow.implicitWidth + Theme.spacingM * 2
                            implicitHeight: Style.buttonHeightXS
                            topLeftRadius: (clearRecentMouse.containsMouse || clearRecentMouse.pressed) ? parent.outerR : parent.innerR
                            bottomLeftRadius: (clearRecentMouse.containsMouse || clearRecentMouse.pressed) ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR
                            bottomRightRadius: parent.outerR
                            color: clearRecentMouse.containsMouse ? Theme.withAlpha(Theme.primary, 0.16) : Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: clearRecentMouse.containsMouse ? Theme.primary : (Theme.outlineMedium ?? Theme.outlineVariant)

                            Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on color { DColorAnim { duration: Theme.shortDuration } }

                            Row {
                                id: clearRecentRow
                                anchors.centerIn: parent
                                spacing: 4
                                DIcon { name: "delete_sweep"; size: 14; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText {
                                    text: "Clear"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.primary
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: clearRecentMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ImageService.clearRecentImages()
                            }
                        }
                    }
                }

                DCarousel {
                    id: recentCarousel
                    Layout.fillWidth: true
                    height: 140
                        preferredItemWidth: Math.min(220, Math.max(160, width * 0.35))
                        smallItemWidth: Style.listItemHeight
                        itemRadius: Style.cornerRadiusM
                        spacing: 10
                        snapMode: ListView.NoSnap
                        cacheBuffer: 2000
                        reuseItems: true
                        model: ImageService.recentImages

                        property real targetContentX: originX
                        property real wheelAccumulator: 0
                        readonly property bool stepAnimRunning: stepAnim.running

                        function scrollBy(wheel) {
                            const isHoriz = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y) || Math.abs(wheel.pixelDelta.x) > Math.abs(wheel.pixelDelta.y);
                            const rawDelta = isHoriz
                                ? (wheel.angleDelta.x !== 0 ? wheel.angleDelta.x : wheel.pixelDelta.x * 10)
                                : (wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y * 6);

                            if (rawDelta === 0) {
                                wheel.accepted = false;
                                return;
                            }

                            const maxX = originX + Math.max(0, contentWidth - width);
                            const currentTarget = stepAnim.running ? targetContentX : contentX;
                            const scrollDir = rawDelta < 0 ? 1 : -1;

                            // Allow vertical wheel to scroll timeline list when hitting edges
                            if (!isHoriz && ((scrollDir < 0 && currentTarget <= originX + 1) || (scrollDir > 0 && currentTarget >= maxX - 1))) {
                                wheelAccumulator = 0;
                                wheel.accepted = false;
                                return;
                            }

                            wheelAccumulator += rawDelta;
                            if (Math.abs(wheelAccumulator) >= (isHoriz ? 50 : 60)) {
                                const stepDir = wheelAccumulator < 0 ? 1 : -1;
                                wheelAccumulator = 0;
                                scrollSingleItem(stepDir);
                            }
                            wheel.accepted = true;
                        }

                        NumberAnimation {
                            id: stepAnim
                            target: recentCarousel
                            property: "contentX"
                            duration: 260
                            easing.type: Easing.OutQuad
                        }

                        function scrollSingleItem(dir) {
                            const step = itemWidth + spacing;
                            const maxX = originX + Math.max(0, contentWidth - width);
                            const base = stepAnim.running ? targetContentX : contentX;
                            targetContentX = Math.max(originX, Math.min(maxX, base + dir * step));
                            stepAnim.stop();
                            stepAnim.duration = 220;
                            stepAnim.from = contentX;
                            stepAnim.to = targetContentX;
                            stepAnim.start();
                        }

                        function scrollBatch(dir) {
                            const batchCount = Math.max(1, arrangement?.large ?? Math.floor(width / (itemWidth + spacing)));
                            const batchStep = batchCount * (itemWidth + spacing);
                            const maxX = originX + Math.max(0, contentWidth - width);
                            const base = stepAnim.running ? targetContentX : contentX;
                            targetContentX = Math.max(originX, Math.min(maxX, base + dir * batchStep));
                            stepAnim.stop();
                            stepAnim.duration = 280;
                            stepAnim.from = contentX;
                            stepAnim.to = targetContentX;
                            stepAnim.start();
                        }

                        delegate: DCarouselItem {
                            id: tile

                            HoverHandler {
                                id: tileHover
                                grabPermissions: PointerHandler.CanTakeOverFromAnything
                            }
                            z: tileHover.hovered ? 5 : 0
                            scale: tileHover.hovered ? 1.02 : 1.0
                            transform: Translate {
                                y: tileHover.hovered ? -3 : 0
                                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                z: 10
                                radius: tileHover.hovered ? Style.cornerRadiusXL : Style.cornerRadiusM
                                Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                color: "transparent"
                                border.width: 1
                                border.color: tileHover.hovered ? Theme.primary : Theme.withAlpha(Theme.outlineVariant, 0.2)
                                Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }

                            required property var modelData
                            required property int index

                            readonly property var itemData: modelData !== undefined ? modelData : (ImageService.recentImages && ImageService.recentImages[index] ? ImageService.recentImages[index] : null)

                            tooltipText: tile.itemData?.name || ""
                            onClicked: {
                                if (tile.itemData && tile.itemData.path) {
                                    const path = tile.itemData.path
                                    const thumb = tile.itemData.thumbnail || ""
                                    Qt.callLater(() => {
                                        ImageService.openImageFromGallery(path, thumb)
                                    })
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.surfaceContainerHigh

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    source: {
                                        if (!tile.itemData) return ""
                                        if (tile.itemData.thumbnail) return "file://" + tile.itemData.thumbnail
                                        return "file://" + tile.itemData.path
                                    }
                                    sourceSize.width: 320
                                    sourceSize.height: 320
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: Math.max(38, nameText.implicitHeight + 16)
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.72) }
                                    }
                                }

                                StyledText {
                                    id: nameText
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 8
                                    text: tile.itemData?.name || ""
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Theme.fontWeightMedium
                                    color: "#FFFFFF"
                                    visible: tile.maskWidth > 64
                                }
                            }
                        }
                    }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 12
                }
            }
        }

        footer: Item {
            width: 1
            height: 80
        }

        onModelChanged: {
            if (root.lastCategory !== ImageService.selectedCategory) {
                root.lastCategory = ImageService.selectedCategory
                root.resetScroll()
            }
        }

        property real prevContentY: -72
        property real accumulatedDown: 0

        onContentYChanged: {
            if (!root.visible) return
            const topY = list.originY < 0 ? list.originY : -72
            root.lastContentY = contentY
            if (contentY <= topY + 12) {
                accumulatedDown = 0
                ImageService.searchBarCollapsed = false
            } else {
                const delta = contentY - prevContentY
                if (delta > 0) {
                    accumulatedDown += delta
                    if (accumulatedDown > 12 && contentY > topY + 20) {
                        if (!ImageService.searchQuery) {
                            ImageService.searchBarCollapsed = true
                        }
                    }
                } else if (delta < -2) {
                    accumulatedDown = 0
                }
            }
            prevContentY = contentY
        }

        delegate: ColumnLayout {
            id: groupDelegate
            required property var modelData
            required property int index

            width: ListView.view ? (ListView.view.width - Theme.spacingM * 2) : 0
            anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
            spacing: 12

            readonly property var groupImages: modelData.images || []
            readonly property var groupPaths: groupImages.map(img => img.path)
            readonly property bool hasMultipleImages: groupImages.length > 1
            readonly property int selectedInGroupCount: {
                // Dependency on gallerySelectedFiles
                const sel = ImageService.gallerySelectedFiles;
                let c = 0;
                for (let i = 0; i < groupPaths.length; i++) {
                    if (sel[groupPaths[i]]) c++;
                }
                return c;
            }
            readonly property bool isGroupAllSelected: groupImages.length > 0 && selectedInGroupCount === groupImages.length
            readonly property bool isGroupIndeterminate: hasMultipleImages && selectedInGroupCount > 0 && !isGroupAllSelected
            readonly property bool isSelectionMode: ImageService.gallerySelectedCount > 0
            readonly property bool showGroupCheckbox: groupImages.length > 0 && (headerHover.hovered || isSelectionMode)

            // Date Group Header with Checkbox
            Item {
                Layout.fillWidth: true
                implicitHeight: Math.max(dateTitle.implicitHeight, Style.iconSize)

                // Entire-day selection frame (outside ColumnLayout flow, segmented across adjacent selected days)
                Rectangle {
                    readonly property bool prevDaySel: {
                        const m = groupDelegate.ListView.view.model;
                        const idx = groupDelegate.index - 1;
                        if (!m || idx < 0 || idx >= m.length) return false;
                        const imgs = m[idx].images || [];
                        if (imgs.length === 0) return false;
                        const sel = ImageService.gallerySelectedFiles;
                        for (let i = 0; i < imgs.length; i++) {
                            if (!sel[imgs[i].path]) return false;
                        }
                        return true;
                    }
                    readonly property bool nextDaySel: {
                        const m = groupDelegate.ListView.view.model;
                        const idx = groupDelegate.index + 1;
                        if (!m || idx < 0 || idx >= m.length) return false;
                        const imgs = m[idx].images || [];
                        if (imgs.length === 0) return false;
                        const sel = ImageService.gallerySelectedFiles;
                        for (let i = 0; i < imgs.length; i++) {
                            if (!sel[imgs[i].path]) return false;
                        }
                        return true;
                    }

                    x: -Style.spacingS
                    y: -Style.spacingS
                    width: groupDelegate.width + Style.spacingM * 2
                    height: groupDelegate.height + Style.spacingS * 2
                    z: -1
                    topLeftRadius: prevDaySel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                    topRightRadius: prevDaySel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                    bottomLeftRadius: nextDaySel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                    bottomRightRadius: nextDaySel ? (Style.cornerRadiusXS ?? 4) : Style.cornerRadiusL
                    transformOrigin: Item.TopLeft
                    opacity: groupDelegate.isGroupAllSelected ? 1.0 : 0.0
                    scale: groupDelegate.isGroupAllSelected ? 1.0 : 0.15
                    color: Theme.withAlpha(Theme.primary, 0.14)
                    border.width: 1.5
                    border.color: Theme.withAlpha(Theme.primary, 0.5)

                    Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on scale { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on topLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on topRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomLeftRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                    Behavior on bottomRightRadius { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                }

                HoverHandler {
                    id: headerHover
                }

                RowLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.spacingS

                    // Calendar icon that animates into Selection Checkbox on hover or selection mode
                    Item {
                        width: Style.iconSize
                        height: Style.iconSize

                        DIcon {
                            anchors.centerIn: parent
                            name: "calendar_today"
                            size: Style.iconSizeSmall
                            color: Theme.surfaceVariantText
                            opacity: groupDelegate.showGroupCheckbox ? 0.0 : 1.0
                            scale: groupDelegate.showGroupCheckbox ? 0.6 : 1.0

                            Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on scale { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                        }

                        // Checkbox for Date Group
                        Rectangle {
                            id: groupCheckBtn
                            anchors.fill: parent
                            radius: height / 2
                            opacity: groupDelegate.showGroupCheckbox ? 1.0 : 0.0
                            visible: opacity > 0
                            color: (groupDelegate.isGroupAllSelected || groupDelegate.isGroupIndeterminate)
                                ? (groupCheckMouse.containsMouse ? Theme.primaryContainer : Theme.primary)
                                : (groupCheckMouse.containsMouse ? Theme.withAlpha(Theme.surfaceVariant, 0.45) : Theme.withAlpha(Theme.surfaceVariant, 0.2))
                            border.color: (groupDelegate.isGroupAllSelected || groupDelegate.isGroupIndeterminate)
                                ? Theme.primary
                                : (groupCheckMouse.containsMouse ? Theme.surfaceText : Theme.withAlpha(Theme.surfaceText, 0.6))
                            border.width: (groupDelegate.isGroupAllSelected || groupDelegate.isGroupIndeterminate) ? 0 : 1.5
                            scale: groupDelegate.showGroupCheckbox ? (groupCheckMouse.pressed ? 0.9 : (groupCheckMouse.containsMouse ? 1.1 : 1.0)) : 0.6

                            Behavior on opacity { DAnim { duration: Theme.shortDuration; easing.bezierCurve: Theme.expressiveCurves.standard } }
                            Behavior on color { ColorAnimation { duration: Theme.shortDuration } }
                            Behavior on border.color { ColorAnimation { duration: Theme.shortDuration } }
                            Behavior on scale { NumberAnimation { duration: Theme.shortDuration; easing.type: Theme.standardEasing } }

                            DIcon {
                                anchors.centerIn: parent
                                visible: groupDelegate.isGroupAllSelected || groupDelegate.isGroupIndeterminate
                                name: groupDelegate.isGroupAllSelected ? "check" : "remove"
                                size: Style.iconSizeSmall
                                color: groupCheckMouse.containsMouse ? Theme.onPrimaryContainer : Theme.primaryText
                            }

                        DTooltipHost {
                            anchors.fill: parent
                            text: groupDelegate.isGroupAllSelected ? "Deselect date" : "Select date"
                        }

                        MouseArea {
                            id: groupCheckMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ImageService.toggleSelectGroup(groupDelegate.groupPaths);
                            }
                        }
                    }
                    }

                    StyledText {
                        id: dateTitle
                        text: groupDelegate.modelData.dateGroup
                        font.pixelSize: Theme.fontSizeMedium + 1
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                    }
                }
            }

            Grid {
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? implicitHeight : 0
                visible: SettingsData.galleryThumbnailLayout !== "masonry"
                columns: root.columns
                columnSpacing: Theme.spacingM
                rowSpacing: Theme.spacingM

                Repeater {
                    model: SettingsData.galleryThumbnailLayout === "masonry" ? [] : groupDelegate.groupImages
                    delegate: GalleryThumbnail {
                        required property int index
                        flickable: null
                        imageItem: modelData
                        tileSize: root.tileWidth
                        isFirstInGroup: (index % Math.max(1, root.columns)) === 0
                        isLastInGroup: (index % Math.max(1, root.columns)) === Math.max(1, root.columns) - 1 || index === groupDelegate.groupImages.length - 1
                        navigationPaths: root.navigationPaths
                    }
                }
            }

            MasonryGrid {
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? implicitHeight : 0
                visible: SettingsData.galleryThumbnailLayout === "masonry"
                model: SettingsData.galleryThumbnailLayout === "masonry" ? groupDelegate.groupImages : []
                columns: root.columns
                tileWidth: root.tileWidth
                spacing: Theme.spacingM
                navigationPaths: root.navigationPaths
            }
        }

        // Empty / loading overlays
        Item {
            anchors.fill: parent
            visible: !ImageService.isGalleryLoading && root.filteredGroups.length === 0
            z: 2

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 12
                DIcon {
                    Layout.alignment: Qt.AlignHCenter
                    name: root.query !== "" ? "search_off" : (ImageService.selectedCategory === "Favorites" ? "favorite_border" : "image_not_supported")
                    size: 40
                    color: root.query !== "" ? Theme.surfaceVariantText : (ImageService.selectedCategory === "Favorites" ? Theme.error : Theme.surfaceVariantText)
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.query !== "" ? ('No results for "' + ImageService.searchQuery + '"') : (ImageService.selectedCategory === "Favorites" ? "No favorite images yet" : "No images found")
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightBold
                    color: Theme.surfaceText
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.query !== "" ? "Try a different search term" : (ImageService.selectedCategory === "Favorites" ? "Click the heart icon on any photo to add it to favorites" : "Add images to your Pictures folder or choose another category")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // Loading indicator centered over list — original
    Item {
        anchors.fill: parent
        visible: ImageService.isGalleryLoading && root.filteredGroups.length === 0
        z: 3
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12
            DIcon { Layout.alignment: Qt.AlignHCenter; name: "sync"; size: 32; color: Theme.primary }
            StyledText { Layout.alignment: Qt.AlignHCenter; text: "Scanning pictures..."; font.pixelSize: Theme.fontSizeMedium; color: Theme.surfaceVariantText }
        }
    }
}
