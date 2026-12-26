import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Widgets
import qs.Services
import qs.DCommon.Common
import qs.DCommon.Widgets

Item {
    id: root

    property int currentIndex: 0
    property string searchQuery: ""
    readonly property var currentFlickable: pageLoader.item

    readonly property var landingPageItems: {
        const items = [
            { key: "gallery", label: "Timeline", icon: "timeline" },
            { key: "favorites", label: "Favorites", icon: "favorite" },
            { key: "albums", label: "Albums", icon: "collections_bookmark" }
        ];
        const folders = (ImageService.quickAccessFolderAlbums || []).concat(ImageService.folderAlbums || []);
        for (let i = 0; i < folders.length; i++) {
            const name = folders[i] && folders[i].name;
            if (name && !items.some(it => it.key === "qa:" + name))
                items.push({ key: "qa:" + name, label: name, icon: "folder" });
        }
        return items;
    }

    readonly property var landingPageOptions: landingPageItems.map(item => item.label)

    readonly property var landingPageIconMap: {
        const map = {};
        for (let i = 0; i < landingPageItems.length; i++) {
            map[landingPageItems[i].label] = landingPageItems[i].icon;
        }
        return map;
    }

    readonly property string landingPageCurrentLabel: {
        const currentKey = SettingsData.galleryLandingPage || "gallery";
        for (let i = 0; i < landingPageItems.length; i++) {
            if (landingPageItems[i].key === currentKey) {
                return landingPageItems[i].label;
            }
        }
        return "Timeline";
    }

    function setLandingPageFromLabel(label) {
        for (let i = 0; i < landingPageItems.length; i++) {
            if (landingPageItems[i].label === label) {
                SettingsData.galleryLandingPage = landingPageItems[i].key;
                return;
            }
        }
        SettingsData.galleryLandingPage = "gallery";
    }

    Loader {
        id: pageLoader
        anchors.fill: parent
        sourceComponent: {
            switch (root.currentIndex) {
            case 0:
                return appearancePage;
            case 1:
                return viewerPage;
            case 2:
                return galleryPage;
            case 3:
                return libraryPage;
            case 4:
                return accountPage;
            case 5:
                return aboutPage;
            default:
                return appearancePage;
            }
        }

        opacity: 1.0
        Behavior on opacity {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.mediumDuration ?? 200
                easing.bezierCurve: Theme.expressiveCurves.expressiveSpatial ?? Theme.expressiveCurves.standard
            }
        }
        Behavior on y {
            enabled: Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.mediumDuration ?? 200
                easing.bezierCurve: Theme.expressiveCurves.expressiveSpatial ?? Theme.expressiveCurves.standard
            }
        }
    }

    property int _prevIndex: 0

    onCurrentIndexChanged: {
        const goingDown = currentIndex > _prevIndex;
        _prevIndex = currentIndex;
        pageLoader.opacity = 0.0;
        pageLoader.y = goingDown ? 16 : -16;
        pageSwitchTimer.restart();
    }

    Timer {
        id: pageSwitchTimer
        interval: 20
        repeat: false
        onTriggered: {
            pageLoader.opacity = 1.0;
            pageLoader.y = 0;
        }
    }

    Component {
        id: appearancePage

        SettingsPage {
            SettingsAppearanceCard {}
        }
    }

    Component {
        id: viewerPage

        SettingsPage {
            SettingsCard {
                title: "Display & backdrop"
                iconName: "display_settings"

                SettingsToggleRow {
                    iconName: "rounded_corner"
                    text: "Rounded image corners"
                    description: "Apply rounded corners to opened images in the viewer"
                    checked: SettingsData.viewerRoundedCorners
                    onToggled: chk => SettingsData.viewerRoundedCorners = chk
                }

                SettingsButtonGroupRow {
                    iconName: "format_color_fill"
                    text: "Viewer background"
                    description: "Background color behind opened images"
                    model: ["Theme", "Black", "White"]
                    currentIndex: SettingsData.viewerBackgroundMode === "black" ? 1 : (SettingsData.viewerBackgroundMode === "white" ? 2 : 0)
                    onSelectionChanged: (idx, sel) => {
                        if (sel) SettingsData.viewerBackgroundMode = idx === 1 ? "black" : (idx === 2 ? "white" : "theme");
                    }
                }

                SettingsToggleRow {
                    iconName: "grid_on"
                    text: "Transparent backdrop"
                    description: "Display transparency checkerboard pattern for transparent images"
                    checked: SettingsData.showCheckerboard
                    onToggled: chk => SettingsData.showCheckerboard = chk
                }
            }

            SettingsCard {
                title: "Controls"
                iconName: "play_circle"

                SettingsToggleRow {
                    iconName: "visibility_off"
                    text: "Auto-hide controls"
                    description: "Automatically hide header and action bar when idle"
                    checked: SettingsData.autoHideControls
                    onToggled: chk => SettingsData.autoHideControls = chk
                }

                SettingsButtonGroupRow {
                    iconName: "fast_forward"
                    text: "Video seek step"
                    description: "Seconds to jump on Shift+Left / Shift+Right"
                    model: ["5s", "10s", "15s", "30s"]
                    currentIndex: {
                        const vals = [5, 10, 15, 30];
                        const idx = vals.indexOf(SettingsData.videoSeekStepSeconds);
                        return idx >= 0 ? idx : 1;
                    }
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        const vals = [5, 10, 15, 30];
                        SettingsData.videoSeekStepSeconds = vals[idx];
                    }
                }
            }

            SettingsCard {
                title: "Actions"
                iconName: "delete_sweep"

                SettingsButtonGroupRow {
                    iconName: "timer"
                    text: "Undo delete timeout"
                    description: "How long the undo bar stays visible after deleting"
                    model: ["3s", "5s", "8s", "15s", "30s"]
                    currentIndex: {
                        const vals = [3, 5, 8, 15, 30];
                        const idx = vals.indexOf(SettingsData.undoTimeoutSeconds);
                        return idx >= 0 ? idx : 2;
                    }
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        const vals = [3, 5, 8, 15, 30];
                        SettingsData.undoTimeoutSeconds = vals[idx];
                    }
                }
            }
        }
    }

    Component {
        id: galleryPage

        SettingsPage {
            SettingsCard {
                title: "Navigation"
                iconName: "explore"

                SettingsDropdownRow {
                    iconName: "home"
                    text: "Startup landing page"
                    description: "Choose which section or folder opens when launching the gallery"
                    options: root.landingPageOptions
                    currentValue: root.landingPageCurrentLabel
                    dropdownWidth: 240
                    onValueChanged: val => root.setLandingPageFromLabel(val)
                }

                SettingsToggleRow {
                    iconName: "bolt"
                    text: "Show quick access in sidebar"
                    description: "Display pinned albums as quick access shortcuts in the gallery sidebar"
                    checked: SettingsData.showQuickAccessInSidebar
                    onToggled: chk => SettingsData.showQuickAccessInSidebar = chk
                }
            }

            SettingsCard {
                title: "Layout"
                iconName: "grid_view"

                SettingsButtonGroupRow {
                    iconName: "calendar_view_week"
                    text: "Timeline view"
                    description: "Group media by day, week, month, or year"
                    model: ["Day", "Week", "Month", "Year"]
                    currentIndex: {
                        if (SettingsData.galleryTimelineGrouping === "week") return 1;
                        if (SettingsData.galleryTimelineGrouping === "month") return 2;
                        if (SettingsData.galleryTimelineGrouping === "year") return 3;
                        return 0;
                    }
                    onSelectionChanged: (idx, sel) => {
                        if (!sel) return;
                        SettingsData.galleryTimelineGrouping = idx === 1 ? "week" : (idx === 2 ? "month" : (idx === 3 ? "year" : "day"));
                    }
                }

                SettingsToggleRow {
                    iconName: "dashboard"
                    text: "Dynamic grid layout"
                    description: "Arrange thumbnails dynamically by aspect ratio (like Google Photos) instead of uniform squares"
                    checked: SettingsData.galleryThumbnailLayout === "masonry"
                    onToggled: chk => {
                        SettingsData.setGalleryThumbnailLayout(chk ? "dynamic" : "square");
                    }
                }

                SettingsSliderRow {
                    iconName: "photo_size_select_actual"
                    text: "Grid item size"
                    description: "Size of thumbnails displayed in timeline and albums"
                    minimum: 80
                    maximum: 280
                    step: 20
                    value: SettingsData.galleryItemSize
                    unit: "px"
                    onSliderValueChanged: newValue => SettingsData.galleryItemSize = newValue
                }
            }
        }
    }

    Component {
        id: libraryPage

        SettingsPage {
            SettingsCard {
                title: "Scanning"
                iconName: "manage_search"

                SettingsToggleRow {
                    iconName: "videocam"
                    text: "Include videos in gallery"
                    description: "Scan and display video files alongside photos in timeline and albums"
                    checked: SettingsData.galleryScanVideos
                    onToggled: chk => {
                        SettingsData.galleryScanVideos = chk;
                        ImageService.rescan();
                    }
                }
            }

            SettingsCard {
                title: "Manage folders"
                iconName: "folder_managed"

                SettingsRow {
                    title: "Add folder to library"
                    subtitle: "Choose a directory to scan and display in gallery and albums"
                    iconName: "create_new_folder"
                    clickable: true
                    showChevron: true
                    onClicked: {
                        ImageService.openAddFolderDialog();
                    }
                }

                Repeater {
                    model: ImageService.watchedFolders || []

                    SettingsRow {
                        required property string modelData
                        required property int index

                        title: modelData.split('/').pop() || modelData
                        subtitle: modelData
                        iconName: "folder"

                        DActionButton {
                            iconName: "delete"
                            
                            
                            tooltipText: "Remove from library"
                            Accessible.name: "Remove folder"
                            onClicked: ImageService.removeWatchedFolder(modelData)
                        }
                    }
                }
            }

            SettingsCard {
                title: "Maintenance"
                iconName: "build"

                SettingsRow {
                    title: "Rescan watched library"
                    subtitle: "Scan all directories now to discover newly added or modified images"
                    iconName: "refresh"
                    clickable: true
                    onClicked: ImageService.rescan()

                    DButton {
                        text: "Rescan"
                        
                        
                        onClicked: ImageService.rescan()
                    }
                }

                SettingsRow {
                    title: "Clear thumbnail cache"
                    subtitle: "Delete generated disk thumbnails to reclaim storage space"
                    iconName: "cached"
                    clickable: true
                    onClicked: ImageService.clearCache()

                    DButton {
                        text: "Clear"
                        
                        
                        onClicked: ImageService.clearCache()
                    }
                }
            }
        }
    }

    Component {
        id: accountPage

        SettingsPage {
            Component.onCompleted: ImageService.refreshGPhotosStatus()

            SettingsCard {
                title: "Google Photos"
                iconUrl: Qt.resolvedUrl("../assets/google-photos.svg").toString()

                SettingsRow {
                    iconName: ImageService.gphotosSessionExpired ? "warning" : (ImageService.gphotosStatus.signedIn ? "verified_user" : "person_off")
                    iconColor: ImageService.gphotosSessionExpired ? Theme.error : Theme.primary
                    title: ImageService.gphotosStatus.signedIn ? (ImageService.gphotosStatus.name || ImageService.gphotosStatus.email || "Connected") : "Not signed in"
                    subtitle: ImageService.gphotosSessionExpired
                        ? "Session expired — sign back in to resume syncing and full-res loading"
                        : (ImageService.gphotosStatus.signedIn
                            ? ((ImageService.gphotosStatus.email ? ImageService.gphotosStatus.email + " • " : "") + (ImageService.gphotosStatus.itemCount || 0) + " photos, " + (ImageService.gphotosStatus.albumCount || 0) + " albums")
                            : "Connect a Google account to show Google Photos in Timeline and Albums")
                    subtitleColor: ImageService.gphotosSessionExpired ? Theme.error : Theme.surfaceVariantText

                    Rectangle {
                        visible: ImageService.gphotosStatus.signedIn && ImageService.gphotosSessionExpired
                        implicitWidth: reloginRow.implicitWidth + 22
                        implicitHeight: 34
                        radius: 17
                        opacity: !ImageService.gphotosBusy ? 1.0 : 0.45
                        color: reloginM.containsMouse ? Theme.withAlpha(Theme.error, 0.88) : Theme.error
                        border.width: 1
                        border.color: Theme.error
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Row {
                            id: reloginRow; anchors.centerIn: parent; spacing: 6
                            DIcon { name: "refresh"; size: 16; color: Theme.onError || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: "Re-login"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.onError || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            id: reloginM
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: ImageService.gphotosStatus.signedIn && ImageService.gphotosSessionExpired && !ImageService.gphotosBusy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: ImageService.reloginGPhotos()
                        }
                    }
                }

                SettingsRow {
                    iconName: "login"
                    title: ImageService.gphotosStatus.signedIn ? "Account Actions" : "Sign in with Google"
                    subtitle: ImageService.gphotosStatus.error ? ImageService.gphotosStatus.error : (ImageService.gphotosBusy ? "Working... check browser if prompted" : "Opens browser for Google Photos authorization")

                    Row {
                        spacing: 4
                        readonly property real outerR: 18
                        readonly property real innerR: 6

                        DButton {
                            visible: !ImageService.gphotosStatus.signedIn
                            enabled: !ImageService.gphotosBusy
                            text: "Login Photos"
                            iconName: "login"
                            buttonHeight: 36
                            onClicked: {
                                if (SettingsData.gphotosClientId.trim() === "" || SettingsData.gphotosClientSecret.trim() === "") {
                                    oauthRequiredPopup.open();
                                } else {
                                    ImageService.signInGPhotos(SettingsData.gphotosClientId, SettingsData.gphotosClientSecret);
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: syncRow.implicitWidth + 24
                            implicitHeight: 36
                            topLeftRadius: parent.outerR
                            bottomLeftRadius: parent.outerR
                            topRightRadius: ImageService.gphotosStatus.signedIn ? (syncM.containsMouse ? parent.outerR : parent.innerR) : parent.outerR
                            bottomRightRadius: ImageService.gphotosStatus.signedIn ? (syncM.containsMouse ? parent.outerR : parent.innerR) : parent.outerR
                            Behavior on topRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180 } }
                            color: SettingsData.gphotosAutoSync
                                ? (syncM.containsMouse ? Theme.withAlpha(Theme.primary, 0.30) : Theme.withAlpha(Theme.primary, 0.18))
                                : (syncM.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                            border.width: 1
                            border.color: SettingsData.gphotosAutoSync ? Theme.primary : Theme.outlineVariant
                            Row {
                                id: syncRow; anchors.centerIn: parent; spacing: 6
                                DIcon { name: SettingsData.gphotosAutoSync ? "sync" : "sync_disabled"; size: 16; color: SettingsData.gphotosAutoSync ? Theme.primary : Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: SettingsData.gphotosAutoSync ? "Auto Sync: On" : "Auto Sync: Off"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: SettingsData.gphotosAutoSync ? Theme.primary : Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                id: syncM; anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsData.gphotosAutoSync = !SettingsData.gphotosAutoSync;
                                    if (SettingsData.gphotosAutoSync && !ImageService.gphotosBusy) {
                                        ImageService.syncGPhotosLibrary();
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: ImageService.gphotosStatus.signedIn
                            implicitWidth: pickRow.implicitWidth + 24
                            implicitHeight: 36
                            radius: pickM.containsMouse ? parent.outerR : parent.innerR
                            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180 } }
                            opacity: !ImageService.gphotosBusy ? 1.0 : 0.45
                            color: pickM.containsMouse ? Theme.withAlpha(Theme.primary, 0.88) : Theme.primary
                            Row {
                                id: pickRow; anchors.centerIn: parent; spacing: 6
                                DIcon { name: "add_photo_alternate"; size: 16; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Pick Photos"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.onPrimary || "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                id: pickM; anchors.fill: parent; hoverEnabled: true; enabled: !ImageService.gphotosBusy
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (SettingsData.gphotosClientId.trim() === "" || SettingsData.gphotosClientSecret.trim() === "") {
                                        oauthRequiredPopup.open();
                                    } else {
                                        ImageService.pickGPhotos();
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: ImageService.gphotosStatus.signedIn
                            implicitWidth: outRow.implicitWidth + 24
                            implicitHeight: 36
                            topLeftRadius: outM.containsMouse ? parent.outerR : parent.innerR
                            bottomLeftRadius: outM.containsMouse ? parent.outerR : parent.innerR
                            topRightRadius: parent.outerR
                            bottomRightRadius: parent.outerR
                            Behavior on topLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 180 } }
                            opacity: !ImageService.gphotosBusy ? 1.0 : 0.45
                            color: outM.containsMouse ? Theme.withAlpha(Theme.error, 0.25) : Theme.errorContainer
                            Row {
                                id: outRow; anchors.centerIn: parent; spacing: 6
                                DIcon { name: "logout"; size: 16; color: Theme.onErrorContainer; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: "Sign out"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.onErrorContainer; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                id: outM; anchors.fill: parent; hoverEnabled: true; enabled: !ImageService.gphotosBusy
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: ImageService.signOutGPhotos()
                            }
                        }
                    }
                }

                SettingsDropdownRow {
                    iconName: "schedule"
                    text: "Full-media cache duration"
                    description: "How long downloaded full-resolution photos and videos are kept before automatic cleanup"
                    readonly property var retentionMap: ([
                        { label: "1 hour", hours: 1 },
                        { label: "6 hours", hours: 6 },
                        { label: "12 hours", hours: 12 },
                        { label: "24 hours", hours: 24 },
                        { label: "3 days", hours: 72 },
                        { label: "7 days", hours: 168 },
                        { label: "30 days", hours: 720 },
                        { label: "Until sign-out", hours: 0 }
                    ])
                    options: retentionMap.map(o => o.label)
                    currentValue: {
                        const h = SettingsData.gphotosFullMediaRetentionHours;
                        const hit = retentionMap.find(o => o.hours === h);
                        return hit ? hit.label : "24 hours";
                    }
                    onValueChanged: val => {
                        const hit = retentionMap.find(o => o.label === val);
                        if (hit)
                            SettingsData.gphotosFullMediaRetentionHours = hit.hours;
                    }
                }
            }

            SettingsCard {
                title: "OAuth Credentials"
                iconName: "key"

                SettingsRow {
                    iconName: "info"
                    title: "Optional — Only required for Pick Photos"
                    subtitle: "Background Auto Sync uses your browser session and does not need a Client ID or Secret"
                }

                SettingsRow {
                    iconName: "key"
                    title: "OAuth Client ID"
                    subtitle: "Google Cloud Desktop OAuth Client ID"

                    DTextField {
                        width: 240
                        text: SettingsData.gphotosClientId
                        placeholderText: "123456-abc.apps.googleusercontent.com"
                        onTextChanged: SettingsData.gphotosClientId = text
                    }
                }

                SettingsRow {
                    iconName: "lock"
                    title: "OAuth Client Secret"
                    subtitle: "Google Cloud Desktop OAuth Client Secret"

                    DTextField {
                        width: 240
                        text: SettingsData.gphotosClientSecret
                        echoMode: TextInput.Password
                        placeholderText: "GOCSPX-..."
                        onTextChanged: SettingsData.gphotosClientSecret = text
                    }
                }
            }

            Popup {
                id: oauthRequiredPopup
                parent: Overlay.overlay
                anchors.centerIn: Overlay.overlay
                width: 380
                modal: true
                focus: true
                padding: 20
                background: Rectangle {
                    color: Theme.surfaceContainer
                    radius: Theme.cornerRadiusL ?? 16
                    border.width: 1
                    border.color: Theme.outlineVariant
                }
                contentItem: ColumnLayout {
                    spacing: 14
                    RowLayout {
                        spacing: 10
                        DIcon { name: "key"; size: 22; color: Theme.primary }
                        StyledText {
                            Layout.fillWidth: true
                            text: "OAuth Credentials Required"
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: "Pick Photos requires both a Google OAuth Client ID and Client Secret. Enter them in the OAuth Credentials section below."
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.WordWrap
                    }
                    DButton {
                        Layout.alignment: Qt.AlignRight
                        text: "OK"
                        backgroundColor: Theme.primary
                        textColor: Theme.onPrimary
                        onClicked: oauthRequiredPopup.close()
                    }
                }
            }
        }
    }

    Component {
        id: aboutPage

        SettingsPage {
            spacing: Theme.spacingL

            DHeroCard {
                brand: "DUX Gallery"
                caption: "v0.8.0 • Part of the Dux Shell ecosystem."

                DButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Support Dux Labs"
                    iconName: "favorite"
                    backgroundColor: Theme.primary
                    textColor: Theme.onPrimary
                    onClicked: Qt.openUrlExternally("https://ko-fi.com/duxlabs")
                }
            }

            DCard {
                width: parent.width
                height: aboutText.implicitHeight + pad * 2
                pad: Theme.spacingL
                restRadius: Theme.groupedListOuterRadius
                color: SettingsMetrics.rowColor

                StyledText {
                    id: aboutText
                    width: parent.width
                    text: 'DUX Gallery is an image viewer and gallery for the modern Linux desktop with a <a href="https://m3.material.io/" style="text-decoration:none; color:%1;">material 3 inspired</a> design, featuring fast pan and zoom, gallery navigation, and album management.<br /><br />It is built with <a href="https://quickshell.org" style="text-decoration:none; color:%1;">Quickshell</a>, a QT6 framework for building desktop shells, and <a href="https://go.dev" style="text-decoration:none; color:%1;">Go</a>, a statically typed, compiled programming language.'.arg(Theme.primary)
                    textFormat: Text.RichText
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    linkColor: Theme.primary
                    wrapMode: Text.WordWrap
                    onLinkActivated: url => Qt.openUrlExternally(url)
                }
            }

            SettingsGroup {
                width: parent.width

                Repeater {
                    model: [
                        { icon: "menu_book", accent: "blue", title: "Docs", subtitle: "duxlabs.dev/docs", url: "https://duxlabs.dev/docs" },
                        { icon: "code", accent: "purple", title: "GitHub", subtitle: "github.com/JDKamalakar/dankapps", url: "https://github.com/JDKamalakar/dankapps" },
                        { icon: "gavel", accent: "green", title: "License", subtitle: "MIT License", url: "https://github.com/JDKamalakar/dankapps/blob/master/LICENSE" }
                    ]

                    SettingsRow {
                        id: aboutLinkRow
                        required property var modelData
                        required property int index

                        width: parent.width
                        iconName: modelData.icon
                        accent: modelData.accent
                        title: modelData.title
                        subtitle: modelData.subtitle
                        clickable: true
                        isFirstInGroup: index === 0
                        isLastInGroup: index === 2
                        onClicked: Qt.openUrlExternally(aboutLinkRow.modelData.url)

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "open_in_new"
                            size: Theme.iconSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
